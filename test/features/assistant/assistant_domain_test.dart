// AI Assistant and History Analysis – data sent, answer parsing, the AI
// requests, the simulated answers and the screen controller, without
// Firebase or an AI service.
// Traceability: AI-FR-01/03/04/05/06/07/08/09, AI-AC-02/03/05/06/08/09/10,
// AI-NFR-01/03/05/06 (G6: 20+ requests incl. failures, no crash).
import 'dart:async';
import 'dart:convert';

import 'package:car_care/features/assistant/application/assistant_controller.dart';
import 'package:car_care/features/assistant/data/ai_car_assistant.dart';
import 'package:car_care/features/assistant/data/simulated_assistant.dart';
import 'package:car_care/features/assistant/domain/assistant.dart';
import 'package:car_care/features/assistant/domain/assistant_electricity.dart';
import 'package:car_care/features/expenses/domain/cost_ledger.dart';
import 'package:car_care/features/expenses/domain/expense.dart';
import 'package:car_care/features/fuel/domain/charging_record.dart';
import 'package:car_care/features/fuel/domain/fuel_record.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/features/vehicles/application/garage_controller.dart';
import 'package:car_care/features/vehicles/domain/vehicle.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/ai/guarded_ai_service.dart';
import 'package:car_care/shared/ai/simulated_ai_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_invoices.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

final _today = DateTime(2026, 12, 14);

MaintenanceRecord _record(
  String id, {
  DateTime? date,
  MaintenanceEventType type = MaintenanceEventType.periodicService,
  int? cost = 50000,
  String? description,
  String vehicleId = 'v1',
}) => MaintenanceRecord(
  id: id,
  vehicleId: vehicleId,
  details: MaintenanceDetails(
    date: date ?? DateTime(2026, 6, 1),
    type: type,
    odometerKm: 40000,
    costAgorot: cost,
    description: description,
  ),
  createdAt: DateTime(2026),
);

Expense _expense(String id, {int amount = 30000, String? note}) => Expense(
  id: id,
  vehicleId: 'v1',
  details: ExpenseDetails(
    amountAgorot: amount,
    date: DateTime(2026, 7, 1),
    category: ExpenseCategory.insurance,
    note: note,
  ),
  createdAt: DateTime(2026),
);

String _answerJson(String text, {bool safety = false}) =>
    jsonEncode({'answer': text, 'safetyConcern': safety});

void main() {
  group('AssistantVehicleData (AI-FR-09: only what is needed)', () {
    test('sends make, model, year, odometer, fuel type and the records; '
        'never the plate, ids or expense notes', () {
      final records = [
        _record('m1', description: 'Oil change', cost: 45050),
        _record('m2', date: DateTime(2026, 9, 1), cost: null),
      ];
      final expenses = [_expense('e1', note: 'Paid by Dana 050-1234567')];
      final data = AssistantVehicleData.of(
        testVehicle(licensePlate: '12-345-67'),
        maintenance: records,
        ledger: CostLedger.of(
          expenses: expenses,
          fuel: const [],
          charging: const [],
          maintenance: records,
        ),
      );
      final json = data.toJson(today: _today);
      final map = jsonDecode(json) as Map<String, dynamic>;

      expect(map['today'], '2026-12-14');
      expect(map['vehicle'], {
        'make': 'Toyota',
        'model': 'Corolla',
        'year': 2020,
        'odometerKm': 54000,
        'vehicleType': 'petrol',
      });
      final maintenance = map['maintenance'] as List;
      expect(maintenance, hasLength(2));
      expect(maintenance.first['date'], '2026-09-01'); // newest first
      expect(maintenance.last['costILS'], 450.5);
      expect(maintenance.last['description'], 'Oil change');
      // The maintenance cost is not repeated as another cost.
      expect(map['otherCosts'], [
        {'date': '2026-07-01', 'category': 'insurance', 'amountILS': 300},
      ]);
      for (final secret in [
        '12-345-67',
        'Dana',
        '050',
        'm1',
        'e1',
        'u1',
        'v1',
      ]) {
        expect(json, isNot(contains(secret)), reason: secret);
      }
      expect(data.recordCount, 3);
      expect(data.period, (DateTime(2026, 6, 1), DateTime(2026, 9, 1)));
    });

    test('sends the vehicle type and powertrain, not the battery capacity', () {
      Map<String, dynamic> vehicleJson(Vehicle vehicle) {
        final json = AssistantVehicleData.of(
          vehicle,
          maintenance: const [],
          ledger: CostLedger.of(
            expenses: const [],
            fuel: const [],
            charging: const [],
            maintenance: const [],
          ),
        ).toJson(today: _today);
        return (jsonDecode(json) as Map<String, dynamic>)['vehicle']
            as Map<String, dynamic>;
      }

      final hybrid = vehicleJson(
        testVehicle(
          vehicleType: VehicleType.plugInHybrid,
          powertrain: Powertrain.electricDiesel,
        ),
      );
      expect(hybrid['vehicleType'], 'plugInHybrid');
      expect(hybrid['powertrain'], 'electricDiesel');

      final electric = vehicleJson(
        testVehicle(
          vehicleType: VehicleType.electric,
          batteryCapacityKwh: 77.4,
        ),
      );
      expect(electric.keys, {
        'make',
        'model',
        'year',
        'odometerKm',
        'vehicleType',
      });
    });

    group('electricity totals (questions only)', () {
      ChargingRecord charge(String id, DateTime at, int km, {int amount = 0}) =>
          ChargingRecord(
            id: id,
            vehicleId: 'v1',
            details: ChargingDetails(
              chargedAt: at,
              energyKwh: 40.1,
              location: ChargingLocation.home,
              amountAgorot: amount,
              tariffPerKwh: 6402,
              odometerKm: km,
              batteryBefore: 31,
              batteryAfter: 81,
            ),
          );
      final charges = [
        charge('c1', DateTime(2026, 10, 30, 7, 45), 10000, amount: 2567),
        charge('c2', DateTime(2026, 11, 2, 19, 5), 10200, amount: 2567),
        charge('c3', DateTime(2026, 11, 9, 6, 15), 10400, amount: 2567),
      ];

      AssistantVehicleData dataOf(
        Vehicle vehicle, {
        List<ChargingRecord>? records,
        List<FuelRecord> refuels = const [],
      }) => AssistantVehicleData.of(
        vehicle,
        maintenance: const [],
        ledger: CostLedger.of(
          expenses: const [],
          fuel: refuels,
          charging: records ?? charges,
          maintenance: const [],
        ),
        electricity: AssistantElectricity.of(
          vehicle,
          refuels: refuels,
          charges: records ?? charges,
        ),
      );
      final electric = testVehicle(
        vehicleType: VehicleType.electric,
        batteryCapacityKwh: 61.7,
      );

      test('an electric vehicle: exact totals and kWh/100 km', () {
        final json = dataOf(electric)
            .toJson(today: _today, withElectricity: true);
        final map = jsonDecode(json) as Map<String, dynamic>;
        final e = map['electricity'] as Map<String, dynamic>;
        expect(e.keys, {
          'note',
          'chargeCount',
          'totalKwh',
          'byMonth',
          'latestKwhPer100Km',
          'averageKwhPer100Km',
        });
        expect(e['chargeCount'], 3);
        expect(e['totalKwh'], 120.3);
        expect(e['byMonth'], [
          {'month': '2026-11', 'kwh': 80.2},
          {'month': '2026-10', 'kwh': 40.1},
        ]);
        expect(e['latestKwhPer100Km'], 15.4); // 50% x 61.7 / 200 km
        // Charging costs are listed and in the totals, once.
        expect((map['otherCosts'] as List).first, {
          'date': '2026-11-09',
          'category': 'charging',
          'amountILS': 25.67,
        });
        final all = (map['totals'] as Map)['allTime'] as Map;
        expect(all['totalILS'], 77.01);
        expect(all['byCategoryILS'], {'charging': 77.01});
      });

      test('data minimisation: no capacity, tariff, time, place or battery '
          'level', () {
        final json = dataOf(electric)
            .toJson(today: _today, withElectricity: true);
        for (final hidden in [
          '61.7',
          '6402',
          '0.64',
          'tariff',
          'apacity',
          'home',
          'ocation',
          '07:45',
          '19:05',
          'battery',
          'c1',
        ]) {
          expect(json, isNot(contains(hidden)), reason: hidden);
        }
      });

      test('the history analysis gets charging as costs only', () {
        final map = jsonDecode(dataOf(electric).toJson(today: _today)) as Map;
        expect(map.containsKey('electricity'), isFalse);
        expect(map['otherCosts'], hasLength(3));
      });

      test('a plug-in hybrid gets the estimated cost, not a consumption', () {
        final e = dataOf(
          testVehicle(
            vehicleType: VehicleType.plugInHybrid,
            powertrain: Powertrain.electricPetrol,
          ),
        ).electricity!.toJson();
        expect(e.containsKey('latestKwhPer100Km'), isFalse);
        // 2 x 25.67 over 400 km.
        expect(e['estimatedFuelAndElectricityCostPer100KmILS'], 12.84);
      });

      test('nothing for a vehicle without charges, or that no longer '
          'charges', () {
        expect(dataOf(electric, records: const []).electricity, isNull);
        expect(dataOf(testVehicle()).electricity, isNull);
        final json = dataOf(testVehicle())
            .toJson(today: _today, withElectricity: true);
        expect((jsonDecode(json) as Map).containsKey('electricity'), isFalse);
      });

      test('daily charging does not push out the other costs', () {
        final data = AssistantVehicleData.of(
          electric,
          maintenance: const [],
          ledger: CostLedger.of(
            expenses: [
              for (var i = 0; i < 80; i++)
                Expense(
                  id: 'e$i',
                  vehicleId: 'v1',
                  details: ExpenseDetails(
                    amountAgorot: 100,
                    date: DateTime(2025, 1, 1 + i),
                    category: ExpenseCategory.other,
                  ),
                ),
            ],
            fuel: const [],
            charging: [
              for (var i = 0; i < 200; i++)
                charge('c$i', DateTime(2026, 1, 1 + i), 1000 + i, amount: 100),
            ],
            maintenance: const [],
          ),
        );
        int of(CostSource s) => data.costs.where((c) => c.source == s).length;
        expect(of(CostSource.charging), AssistantVehicleData.maxEnergyCosts);
        expect(of(CostSource.expense), 60);
        expect(data.costs, hasLength(AssistantVehicleData.maxCosts));
      });
    });

    test('limits the records and clips long descriptions', () {
      final records = [
        for (var i = 0; i < 80; i++)
          _record(
            'm$i',
            description: 'x' * 500,
            date: DateTime(2020, 1, 1 + i),
          ),
      ];
      final data = AssistantVehicleData.of(
        testVehicle(),
        maintenance: records,
        ledger: CostLedger.of(
          expenses: const [],
          fuel: const [],
          charging: const [],
          maintenance: const [],
        ),
      );
      expect(data.maintenance, hasLength(AssistantVehicleData.maxMaintenance));
      expect(data.maintenance.first.date, DateTime(2020, 1, 80));
      final first =
          (jsonDecode(data.toJson(today: _today))['maintenance'] as List).first;
      expect(
        (first['description'] as String).length,
        AssistantVehicleData.maxDescription,
      );
      expect(first['description'], endsWith('…'));
    });
  });

  group('AssistantCostTotals (totals computed by the app, not the AI)', () {
    Map<String, dynamic> totalsOf(
      List<MaintenanceRecord> records,
      List<Expense> expenses,
    ) {
      final data = AssistantVehicleData.of(
        testVehicle(),
        maintenance: records,
        ledger: CostLedger.of(
          expenses: expenses,
          fuel: const [],
          charging: const [],
          maintenance: records,
        ),
      );
      return (jsonDecode(data.toJson(today: _today)) as Map)['totals']
          as Map<String, dynamic>;
    }

    Expense expenseOn(String id, DateTime date, ExpenseCategory c, int a) =>
        Expense(
          id: id,
          vehicleId: 'v1',
          details: ExpenseDetails(amountAgorot: a, date: date, category: c),
          createdAt: DateTime(2026),
        );

    test('per year, per month and overall, exact to the agora '
        '(the QA history where Gemini answered ₪3,895.30)', () {
      final records = [
        _record('s1', date: DateTime(2025, 6, 10), cost: 52000),
        _record('s2', date: DateTime(2026, 1, 15), cost: 54000),
        _record('r1', date: DateTime(2026, 4, 2), cost: 185000),
        _record('i1', date: DateTime(2026, 6, 25), cost: 9500),
        _record('r2', date: DateTime(2026, 9, 20), cost: 62000),
        _record('s3', date: DateTime(2026, 12, 14), cost: 69030),
        _record('n1', date: DateTime(2026, 3, 1), cost: null), // no cost
      ];
      final expenses = [
        expenseOn(
          'e1',
          DateTime(2026, 1, 1),
          ExpenseCategory.insurance,
          420000,
        ),
        expenseOn(
          'e2',
          DateTime(2026, 6, 25),
          ExpenseCategory.licensing,
          135000,
        ),
      ];
      final totals = totalsOf(records, expenses);

      expect(totals['note'], contains('never add amounts yourself'));
      expect(totals['allTime'], {
        'totalILS': 9865.3,
        'costCount': 8,
        'byCategoryILS': {
          'maintenance': 4315.3,
          'insurance': 4200,
          'licensing': 1350,
        },
      });
      final byYear = totals['byYear'] as List;
      expect(byYear.map((y) => y['year']), [2026, 2025]); // newest first
      expect(byYear.first, {
        'year': 2026,
        'totalILS': 9345.3,
        'costCount': 7,
        'byCategoryILS': {
          'maintenance': 3795.3,
          'insurance': 4200,
          'licensing': 1350,
        },
      });
      expect(byYear.last['totalILS'], 520);
      final byMonth = totals['byMonth'] as List;
      expect(byMonth.first, {
        'month': '2026-12',
        'totalILS': 690.3,
        'costCount': 1,
        'byCategoryILS': {'maintenance': 690.3},
      });
      final june = byMonth.firstWhere((m) => m['month'] == '2026-06');
      expect(june['totalILS'], 1445); // 95 + 1,350
    });

    test('sums in agorot, so amounts never pick up floating-point errors', () {
      final records = [
        _record('a', date: DateTime(2026, 5, 1), cost: 10),
        _record('b', date: DateTime(2026, 5, 2), cost: 20),
      ];
      final totals = totalsOf(records, const []);
      expect(totals['allTime']['totalILS'], 0.3); // not 0.30000000000000004
    });

    test('cover every record, also those beyond the listed ones', () {
      final records = [
        for (var i = 0; i < 80; i++)
          _record('m$i', date: DateTime(2020, 1, 1 + i), cost: 10000),
      ];
      final data = AssistantVehicleData.of(
        testVehicle(),
        maintenance: records,
        ledger: CostLedger.of(
          expenses: const [],
          fuel: const [],
          charging: const [],
          maintenance: records,
        ),
      );
      expect(data.maintenance, hasLength(AssistantVehicleData.maxMaintenance));
      final totals = jsonDecode(data.toJson(today: _today))['totals'];
      expect(totals['allTime']['totalILS'], 8000);
      expect(totals['allTime']['costCount'], 80);
    });

    test('list at most the most recent months', () {
      final records = [
        for (var i = 0; i < 30; i++)
          _record('m$i', date: DateTime(2024, 1 + i, 5), cost: 100),
      ];
      final byMonth = totalsOf(records, const [])['byMonth'] as List;
      expect(byMonth, hasLength(AssistantCostTotals.maxMonths));
      expect(byMonth.first['month'], '2026-06');
      expect(byMonth.last['month'], '2024-07');
    });

    test('without costs: zero totals and no years or months', () {
      final totals = totalsOf([_record('m', cost: null)], const []);
      expect(totals['allTime'], {
        'totalILS': 0,
        'costCount': 0,
        'byCategoryILS': <String, dynamic>{},
      });
      expect(totals['byYear'], isEmpty);
      expect(totals['byMonth'], isEmpty);
    });

    test('the assistant and the analysis are told to quote the totals', () {
      for (final instruction in [
        AiCarAssistant.assistantInstruction('he'),
        AiCarAssistant.analysisInstruction('en'),
      ]) {
        expect(instruction, contains('"totals"'));
        expect(instruction, contains('Never add, subtract'));
      }
    });

    // BUG-QA-02 (QA 15/12/2026): a real Hebrew analysis contained "太郎"
    // and Arabic letters inside a Hebrew word; answers showed raw dates
    // ("2026-12-10") and amounts ("850.0 ILS").
    test('both are told the script and the date and amount formats', () {
      for (final instruction in [
        AiCarAssistant.assistantInstruction('he'),
        AiCarAssistant.analysisInstruction('he'),
        AiCarAssistant.assistantInstruction('en'),
        AiCarAssistant.analysisInstruction('en'),
      ]) {
        expect(
          instruction,
          contains('Never mix in letters of another alphabet'),
        );
        expect(instruction, contains('Arabic letters for Arabic'));
        expect(instruction, contains('₪2,500'));
        expect(instruction, contains('never as raw dates'));
      }
    });

    // BUG-QA-03: "2026 ?" in the Hebrew UI, after an English exchange, was
    // answered in English.
    test('a question without a language gets the app language, whatever '
        'the earlier messages use', () {
      final he = AiCarAssistant.assistantInstruction('he');
      expect(he, contains('write in Hebrew, even when earlier messages'));
    });
  });

  group('AssistantParser', () {
    test('reads an answer, also inside a code fence', () {
      final a = AssistantParser.answer(
        '```json\n${_answerJson(' Hi ', safety: true)}\n```',
      );
      expect(a.text, 'Hi');
      expect(a.safetyConcern, isTrue);
      expect(AssistantParser.answer(_answerJson('Hi')).safetyConcern, isFalse);
      expect(
        AssistantParser.answer('{"answer":"Hi","safetyConcern":"yes"}')
            .safetyConcern,
        isFalse,
      );
    });

    test('rejects answers it cannot use', () {
      for (final bad in [
        '',
        'text',
        '[]',
        '{}',
        '{"answer":"  "}',
        '{"answer":3}',
      ]) {
        expect(
          () => AssistantParser.answer(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('reads an analysis, dropping invalid items and limiting the size', () {
      final a = AssistantParser.analysis(
        jsonEncode({
          'repeats': ['Oil change twice', 3, '  ', null],
          'unusualCosts': 'not a list',
          'observations': [for (var i = 0; i < 20; i++) 'o$i'],
          'suggestions': ['y' * 1000],
          'limitations': '  Few records ',
        }),
      );
      expect(a.repeats, ['Oil change twice']);
      expect(a.unusualCosts, isEmpty);
      expect(a.observations, hasLength(AssistantParser.maxItems));
      expect(a.suggestions.single.length, AssistantParser.maxItem);
      expect(a.limitations, 'Few records');
      expect(AssistantParser.analysis('{}').isEmpty, isTrue);
      expect(() => AssistantParser.analysis('[1]'), throwsFormatException);
    });
  });

  group('AiCarAssistant', () {
    AssistantVehicleData vehicleData({
      List<MaintenanceRecord> records = const [],
    }) => AssistantVehicleData.of(
      testVehicle(),
      maintenance: records,
      ledger: CostLedger.of(
        expenses: const [],
        fuel: const [],
        charging: const [],
        maintenance: records,
      ),
    );

    test(
      'a general question: no vehicle data, the language and the rules',
      () async {
        final ai = FakeAiService(response: _answerJson('Every 10,000 km.'));
        final answer = await AiCarAssistant(ai, clock: () => _today).ask(
          question: 'How often should I change the oil?',
          history: const [],
          vehicle: null,
          languageCode: 'he',
        );
        expect(answer.text, 'Every 10,000 km.');
        final request = ai.requests.single;
        expect(request.purpose, AiPurpose.assistant);
        expect(request.responseSchema, AiCarAssistant.answerSchema);
        // The answer follows the question's language; the app language
        // (Hebrew here) is only the fallback.
        expect(
          request.systemInstruction,
          contains('same language as the user\'s latest question'),
        );
        expect(
          request.systemInstruction,
          contains(
            'cannot be told (for example only numbers), write in Hebrew,',
          ),
        );
        expect(
          request.systemInstruction,
          isNot(contains('Write every text in Hebrew.')),
        );
        expect(
          request.systemInstruction,
          contains('not a professional diagnosis'),
        );
        expect(request.systemInstruction, contains('qualified mechanic'));
        expect(request.systemInstruction, contains('Never invent'));
        final text = (request.turns.single.parts.single as AiTextPart).text;
        expect(text, contains('No vehicle was chosen'));
        expect(text, endsWith('Question: How often should I change the oil?'));
      },
    );

    test('a question about a vehicle carries its data and at most the last '
        '3 exchanges', () async {
      final ai = FakeAiService(response: _answerJson('OK'));
      await AiCarAssistant(ai, clock: () => _today).ask(
        question: 'Q5',
        history: [
          for (var i = 1; i <= 4; i++)
            AssistantExchange(question: 'Q$i', answer: 'A$i'),
        ],
        vehicle: vehicleData(records: [_record('m1')]),
        languageCode: 'en',
      );
      final turns = ai.requests.single.turns;
      expect(turns, hasLength(7));
      expect((turns.first.parts.single as AiTextPart).text, 'Q2');
      expect(turns[1].role, AiRole.model);
      final last = (turns.last.parts.single as AiTextPart).text;
      expect(last, contains('Vehicle data (JSON): {"today":"2026-12-14"'));
      expect(last, contains('"make":"Toyota"'));
      expect(
        ai.requests.single.systemInstruction,
        contains(
          'cannot be told (for example only numbers), write in English,',
        ),
      );
    });

    test('an analysis sends the vehicle data and reads the result', () async {
      final ai = FakeAiService(
        response: jsonEncode({
          'repeats': ['Brakes twice'],
          'suggestions': [],
        }),
      );
      final a = await AiCarAssistant(ai, clock: () => _today).analyze(
        vehicle: vehicleData(records: [_record('m1')]),
        languageCode: 'en',
      );
      expect(a.repeats, ['Brakes twice']);
      final request = ai.requests.single;
      expect(request.purpose, AiPurpose.historyAnalysis);
      expect(request.responseSchema, AiCarAssistant.analysisSchema);
      expect(
        request.systemInstruction,
        contains('do not draw firm conclusions'),
      );
      expect(
        request.systemInstruction,
        contains('never orders or a diagnosis'),
      );
    });

    test('BUG-QA-03: a question without words names the app language next '
        'to it, even after English messages', () async {
      final ai = FakeAiService(response: _answerJson('OK'));
      final assistant = AiCarAssistant(ai);
      const history = [
        AssistantExchange(question: 'Fuel in November?', answer: '₪420'),
      ];
      String lastTurn() =>
          (ai.requests.last.turns.last.parts.single as AiTextPart).text;

      await assistant.ask(
        question: '2026 ?',
        history: history,
        vehicle: null,
        languageCode: 'he',
      );
      expect(
        lastTurn(),
        endsWith('The question has no words: write the answer in Hebrew.'),
      );

      await assistant.ask(
        question: 'And in 2026?',
        history: history,
        vehicle: null,
        languageCode: 'he',
      );
      expect(lastTurn(), isNot(contains('has no words')));
    });

    group('BUG-QA-02 / H1: letters of another alphabet in an answer', () {
      Future<String> ask(
        _SequenceAi ai,
        String question, {
        List<AssistantExchange> history = const [],
      }) async => (await AiCarAssistant(ai).ask(
        question: question,
        history: history,
        vehicle: null,
        languageCode: 'he',
      )).text;

      test('a stray letter makes the request run once more', () async {
        final ai = _SequenceAi([
          _answerJson('מומלץ לגשת למכنאי מוסמך.'),
          _answerJson('מומלץ לגשת למכונאי מוסמך.'),
        ]);
        expect(await ask(ai, 'מה לעשות?'), 'מומלץ לגשת למכונאי מוסמך.');
        expect(ai.requests, 2);
      });

      test('a stray letter written as a JSON escape counts too', () async {
        final ai = _SequenceAi([
          '{"answer":"\\u05de\\u05db\\u0646"}',
          _answerJson('מכונאי'),
        ]);
        expect(await ask(ai, 'מה?'), 'מכונאי');
        expect(ai.requests, 2);
      });

      test('nothing is deleted: the answer with fewer stray letters is kept '
          'as it is', () async {
        final ai = _SequenceAi([
          _answerJson('החלפת בלמים 太郎 אצל מכنאי'), // 3 stray letters
          _answerJson('בדיקה אצל מכنאי'), // 1
        ]);
        expect(await ask(ai, 'מה?'), 'בדיקה אצל מכنאי');
        expect(ai.requests, 2);

        final analysis = _SequenceAi([
          jsonEncode({
            'suggestions': ['בדיקה אצל מכنאי'],
          }),
          jsonEncode({
            'suggestions': ['בדיקה 太郎'],
          }),
        ]);
        final a = await AiCarAssistant(analysis).analyze(
          vehicle: vehicleData(records: [_record('m1')]),
          languageCode: 'he',
        );
        expect(a.suggestions, ['בדיקה אצל מכنאי']); // first: fewer
        expect(analysis.requests, 2);
      });

      test(
        'a failed second request keeps the first answer unchanged',
        () async {
          final ai = _SequenceAi([_answerJson('למכنאי')], failSecond: true);
          expect(await ask(ai, 'q'), 'למכنאי');
          expect(ai.requests, 2);
        },
      );

      // Legitimate answers in each language: one request, text unchanged,
      // although they use letters that the question does not contain.
      final languages = {
        'Hebrew': (
          'כל כמה זמן להחליף שמן?',
          'מומלץ להחליף שמן כל 10,000 ק"מ או פעם בשנה, למשל ב-5 בספטמבר 2026 '
              '(עלות משוערת ₪800).',
        ),
        'English': (
          'How often should I change the oil?',
          'Every 10,000 km or once a year, for example on 5 September 2026 '
              '(about ₪800).',
        ),
        'Arabic': (
          'كم مرة يجب تغيير الزيت؟',
          'يُنصح بتغيير الزيت كل 10,000 كم أو مرة في السنة، مثلاً في 5 سبتمبر '
              '2026 (حوالي ₪800).',
        ),
        'Russian': (
          'Как часто менять масло?',
          'Рекомендуется менять масло каждые 10 000 км или раз в год, '
              'например 5 сентября 2026 (около ₪800).',
        ),
      };
      for (final MapEntry(key: language, value: (question, answer))
          in languages.entries) {
        test(
          'an answer in $language to a question in $language is kept',
          () async {
            final ai = _SequenceAi([_answerJson(answer)]);
            expect(await ask(ai, question), answer);
            expect(ai.requests, 1);
          },
        );
      }

      test('an alphabet used earlier in the conversation is allowed', () async {
        const answer = 'ТО הוא טיפול תקופתי.';
        final ai = _SequenceAi([_answerJson(answer)]);
        expect(
          await ask(
            ai,
            'ומה זה אומר?',
            history: const [
              AssistantExchange(question: 'Что такое ТО?', answer: 'Сервис.'),
            ],
          ),
          answer,
        );
        expect(ai.requests, 1);
      });

      test('an Arabic question does not allow Chinese letters', () async {
        final ai = _SequenceAi([
          _answerJson('يُنصح بالفحص 太郎'),
          _answerJson('يُنصح بالفحص لدى ميكانيكي.'),
        ]);
        expect(await ask(ai, 'ماذا أفعل؟'), 'يُنصح بالفحص لدى ميكانيكي.');
        expect(ai.requests, 2);
      });
    });

    test(
      'an unusable answer and service failures become AiExceptions',
      () async {
        final ai = FakeAiService(response: 'not json');
        final assistant = AiCarAssistant(ai);
        await expectLater(
          assistant.ask(
            question: 'q',
            history: const [],
            vehicle: null,
            languageCode: 'en',
          ),
          throwsA(
            isA<AiException>().having(
              (e) => e.failure,
              'failure',
              AiFailure.invalidResponse,
            ),
          ),
        );
        ai.failure = AiFailure.timeout;
        await expectLater(
          assistant.analyze(vehicle: vehicleData(), languageCode: 'en'),
          throwsA(
            isA<AiException>().having(
              (e) => e.failure,
              'failure',
              AiFailure.timeout,
            ),
          ),
        );
      },
    );
  });

  group('simulated answers (local runs)', () {
    final assistant = AiCarAssistant(
      SimulatedAiService({
        AiPurpose.assistant: simulatedAssistantResponse,
        AiPurpose.historyAnalysis: simulatedAnalysisResponse,
      }, delay: Duration.zero),
      clock: () => _today,
    );

    test('flag safety questions and say when the answer is general', () async {
      final a = await assistant.ask(
        question: 'The brakes make a noise',
        history: const [],
        vehicle: null,
        languageCode: 'en',
      );
      expect(a.safetyConcern, isTrue);
      expect(a.text, contains('general answer'));
      final he = await assistant.ask(
        question: 'כל כמה זמן להחליף שמן?',
        history: const [],
        vehicle: null,
        languageCode: 'he',
      );
      expect(he.safetyConcern, isFalse);
      expect(he.text, contains('תשובה כללית'));
    });

    test('answer in the language of the question, not the app', () async {
      final english = await assistant.ask(
        question: 'How often should I change the oil?',
        history: const [],
        vehicle: null,
        languageCode: 'he', // Hebrew app
      );
      expect(english.text, contains('general answer'));
      final hebrew = await assistant.ask(
        question: 'כל כמה זמן להחליף שמן?',
        history: const [],
        vehicle: null,
        languageCode: 'en', // English app
      );
      expect(hebrew.text, contains('תשובה כללית'));
      // No letters: the app's language.
      final digits = await assistant.ask(
        question: '10000?',
        history: const [],
        vehicle: null,
        languageCode: 'he',
      );
      expect(digits.text, contains('תשובה כללית'));
    });

    test('the analysis finds repeats and unusual costs in the data', () async {
      final records = [
        _record('m1', cost: 40000, date: DateTime(2026, 1, 1)),
        _record('m2', cost: 42000, date: DateTime(2026, 6, 1)),
        _record('m3', cost: 250000, type: MaintenanceEventType.repair),
      ];
      final a = await assistant.analyze(
        vehicle: AssistantVehicleData.of(
          testVehicle(),
          maintenance: records,
          ledger: CostLedger.of(
            expenses: const [],
            fuel: const [],
            charging: const [],
            maintenance: records,
          ),
        ),
        languageCode: 'en',
      );
      expect(a.repeats.single, startsWith('periodicService: 2 records'));
      expect(a.unusualCosts.single, contains('repair'));
      expect(a.limitations, isNull);
    });
  });

  group('AssistantController', () {
    late FakeVehicleRepository vehicles;
    late FakeMaintenanceRepository maintenance;
    late FakeExpenseRepository expenses;
    late GarageController garage;
    late FakeAiService ai;
    late AssistantController controller;

    setUp(() async {
      vehicles = FakeVehicleRepository(
        initial: [
          testVehicle(id: 'v1', createdAt: DateTime(2025)),
          testVehicle(
            id: 'v2',
            make: 'Kia',
            model: 'Niro',
            createdAt: DateTime(2025),
          ),
        ],
      );
      maintenance = FakeMaintenanceRepository();
      expenses = FakeExpenseRepository();
      garage = GarageController(repository: vehicles, ownerId: 'u1')..start();
      ai = FakeAiService(response: _answerJson('An answer'));
      controller = AssistantController(
        assistant: AiCarAssistant(ai, clock: () => _today),
        services: fakeGarageServices(
          vehicles: vehicles,
          maintenance: maintenance,
          expenses: expenses,
        ),
        garage: garage,
      );
      await pumpEventQueue();
    });

    tearDown(() {
      controller.dispose();
      garage.dispose();
      vehicles.dispose();
    });

    test('AI-AC-01: a general question gets an answer based on general '
        'knowledge', () async {
      await controller.ask(
        '  How often should I rotate tyres? ',
        languageCode: 'en',
      );
      expect(controller.messages, hasLength(2));
      expect(
        (controller.messages.first as AssistantQuestion).text,
        'How often should I rotate tyres?',
      );
      final reply = controller.messages.last as AssistantReply;
      expect(reply.answer.text, 'An answer');
      expect(reply.basis.isGeneral, isTrue);
      expect(controller.failure, isNull);
      expect(controller.isBusy, isFalse);
    });

    test('empty questions are ignored', () async {
      await controller.ask('   ', languageCode: 'en');
      expect(controller.messages, isEmpty);
      expect(ai.requests, isEmpty);
    });

    test('NFR-02: the request is shown as running at once', () async {
      ai.gate = Completer<void>();
      final done = controller.ask('q', languageCode: 'en');
      expect(controller.isBusy, isTrue);
      expect(controller.canSend, isFalse);
      ai.gate!.complete();
      await done;
      expect(controller.isBusy, isFalse);
    });

    test('AI-AC-02: a vehicle without maintenance records gets a general '
        'answer, and it is marked', () async {
      controller.selectVehicle('v1');
      expect(controller.isLoadingRecords, isTrue);
      expect(controller.canSend, isFalse);
      await pumpEventQueue();
      expect(controller.vehicleHasNoMaintenance, isTrue);
      await controller.ask('Is my car due for service?', languageCode: 'en');
      final reply = controller.messages.last as AssistantReply;
      expect(reply.basis.isGeneral, isFalse);
      expect(reply.basis.maintenanceCount, 0);
    });

    test(
      'the chosen vehicle\'s records are sent and the basis counts them',
      () async {
        maintenance.seed('u1', _record('m1'));
        maintenance.seed('u1', _record('m2', vehicleId: 'v2'));
        expenses.seed('u1', _expense('e1'));
        controller.selectVehicle('v1');
        await pumpEventQueue();
        expect(controller.vehicleHasNoMaintenance, isFalse);
        await controller.ask('q', languageCode: 'en');
        final reply = controller.messages.last as AssistantReply;
        expect(reply.basis.vehicleName, 'Toyota Corolla 2020');
        expect(reply.basis.maintenanceCount, 1);
        expect(reply.basis.costCount, 1);
        final sent =
            (ai.requests.single.turns.last.parts.single as AiTextPart).text;
        expect(sent, contains('"category":"insurance"'));
        expect(sent, isNot(contains('12-345-67')));
      },
    );

    test('earlier exchanges are sent as context, in memory only', () async {
      await controller.ask('First', languageCode: 'en');
      await controller.ask('Second', languageCode: 'en');
      final turns = ai.requests.last.turns;
      expect((turns.first.parts.single as AiTextPart).text, 'First');
      expect(turns, hasLength(3));
    });

    test('AI-AC-03/08: a failure is reported and the same request can be '
        'retried', () async {
      ai.failure = AiFailure.timeout;
      await controller.ask('q', languageCode: 'en');
      expect(controller.failure, AiFailure.timeout);
      expect(controller.messages, hasLength(1)); // the question stays
      expect(controller.canSend, isTrue);

      ai.failure = null;
      await controller.retry();
      expect(controller.failure, isNull);
      expect(controller.messages, hasLength(2));
      expect(controller.messages.last, isA<AssistantReply>());
      expect(ai.requests, hasLength(2));
    });

    test('AI-AC-06: an analysis without records sends nothing and says there '
        'isn\'t enough data', () async {
      controller.selectVehicle('v1');
      await pumpEventQueue();
      await controller.analyze(languageCode: 'en');
      expect(controller.messages.last, isA<AssistantNotEnoughData>());
      expect(ai.requests, isEmpty);
    });

    test('AI-AC-05/06: an analysis is based on the records and limited with '
        'few records', () async {
      ai.response = jsonEncode({
        'observations': ['One service'],
      });
      maintenance.seed('u1', _record('m1'));
      controller.selectVehicle('v1');
      await pumpEventQueue();
      await controller.analyze(languageCode: 'en');
      final reply = controller.messages.last as AssistantAnalysisReply;
      expect(reply.analysis.observations, ['One service']);
      expect(reply.basis.recordCount, 1);
      expect(reply.isLimited, isTrue);
      expect(ai.requests.single.purpose, AiPurpose.historyAnalysis);
    });

    test('an analysis needs a vehicle', () async {
      expect(controller.canAnalyze, isFalse);
      await controller.analyze(languageCode: 'en');
      expect(controller.messages, isEmpty);
    });

    test('an archived or deleted vehicle is no longer used', () async {
      controller.selectVehicle('v2');
      await pumpEventQueue();
      expect(controller.vehicle?.id, 'v2');
      await vehicles.deleteVehicle(ownerId: 'u1', vehicleId: 'v2');
      await pumpEventQueue();
      expect(controller.vehicle, isNull);
      await controller.ask('q', languageCode: 'en');
      expect(
        (controller.messages.last as AssistantReply).basis.isGeneral,
        isTrue,
      );
    });

    test('G6 / AI-AC-09: 24 requests with simulated failures all end in an '
        'answer or a clear failure, without a crash', () async {
      maintenance.seed('u1', _record('m1'));
      controller.selectVehicle('v1');
      await pumpEventQueue();
      final failures = [null, ...AiFailure.values];
      var answers = 0;
      var failed = 0;
      for (var i = 0; i < 24; i++) {
        ai.failure = failures[i % failures.length];
        ai.response = i % 5 == 4 ? 'broken' : _answerJson('A$i');
        final before = controller.messages.length;
        if (i.isEven) {
          await controller.ask('Q$i', languageCode: 'en');
        } else {
          ai.response = i % 5 == 4
              ? 'broken'
              : jsonEncode({
                  'observations': ['o'],
                });
          await controller.analyze(languageCode: 'en');
        }
        expect(controller.isBusy, isFalse);
        final answered = controller.messages.length == before + 2;
        expect(
          answered || controller.failure != null,
          isTrue,
          reason: 'request $i',
        );
        answered ? answers++ : failed++;
      }
      expect(answers + failed, 24);
      expect(failed, greaterThan(0));
      expect(answers, greaterThan(0));
    });

    test(
      'AI-AC-10: no conversation text, vehicle data or plate is logged',
      () async {
        final logs = <String>[];
        final original = debugPrint;
        debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
        addTearDown(() => debugPrint = original);
        final guarded = AssistantController(
          assistant: AiCarAssistant(GuardedAiService(ai)),
          services: fakeGarageServices(
            vehicles: vehicles,
            maintenance: maintenance,
          ),
          garage: garage,
        );
        addTearDown(guarded.dispose);
        maintenance.seed(
          'u1',
          _record('m1', description: 'Secret garage note'),
        );
        guarded.selectVehicle('v1');
        await pumpEventQueue();
        ai.failure = AiFailure.unavailable;
        await guarded.ask('My secret question', languageCode: 'en');
        ai.failure = null;
        ai.response = 'broken';
        await guarded.ask('Another secret', languageCode: 'en');
        expect(logs, isNotEmpty);
        for (final line in logs) {
          for (final secret in ['secret', 'Secret', '12-345-67', 'Toyota']) {
            expect(line, isNot(contains(secret)), reason: line);
          }
        }
      },
    );

    test(
      'OQ-16: the conversation is not kept after the screen closes',
      () async {
        await controller.ask('q', languageCode: 'en');
        expect(controller.messages, isNotEmpty);
        final other = AssistantController(
          assistant: AiCarAssistant(ai),
          services: fakeGarageServices(vehicles: vehicles),
          garage: garage,
        );
        addTearDown(other.dispose);
        expect(other.messages, isEmpty);
      },
    );
  });
}

/// [AiService] returning [responses] in turn (the last one again after the
/// end); with [failSecond], the second request fails.
class _SequenceAi implements AiService {
  _SequenceAi(this.responses, {this.failSecond = false});

  final List<String> responses;
  final bool failSecond;
  int requests = 0;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    requests++;
    if (failSecond && requests == 2) {
      throw const AiException(AiFailure.network);
    }
    return AiResponse(responses[(requests - 1).clamp(0, responses.length - 1)]);
  }
}
