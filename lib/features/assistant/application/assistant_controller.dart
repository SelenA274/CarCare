import 'package:flutter/foundation.dart';

import '../../../shared/ai/ai_service.dart';
import '../../../shared/data/data_failure.dart';
import '../../expenses/application/vehicle_records_controller.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/assistant.dart';
import '../domain/assistant_electricity.dart';

/// What an answer or analysis is based on, worked out by the app (not by
/// the AI service), so the screen can always say it (AI-FR-06, NFR-13).
@immutable
class AssistantBasis {
  const AssistantBasis.general()
    : vehicleName = null,
      maintenanceCount = 0,
      costCount = 0,
      usesElectricity = false,
      period = null;

  /// [usesElectricity]: the electricity totals were sent too, when the
  /// vehicle has them (questions only).
  AssistantBasis.of(AssistantVehicleData data, {bool usesElectricity = false})
    : usesElectricity = usesElectricity && data.electricity != null,
      vehicleName = '${data.vehicle.displayName} ${data.vehicle.details.year}',
      maintenanceCount = data.maintenance.length,
      costCount = data.costs.length,
      period = data.period;

  /// `null` for a general answer (no vehicle chosen).
  final String? vehicleName;
  final int maintenanceCount;
  final int costCount;
  final bool usesElectricity;
  final (DateTime, DateTime)? period;

  bool get isGeneral => vehicleName == null;
  int get recordCount => maintenanceCount + costCount;
}

/// One item of the conversation, kept in memory only (AI-FR-09, OQ-16).
@immutable
sealed class AssistantMessage {
  const AssistantMessage();
}

final class AssistantQuestion extends AssistantMessage {
  const AssistantQuestion(this.text);
  final String text;
}

/// The user asked for a history analysis of [vehicleName].
final class AssistantAnalysisRequest extends AssistantMessage {
  const AssistantAnalysisRequest(this.vehicleName);
  final String vehicleName;
}

final class AssistantReply extends AssistantMessage {
  const AssistantReply(this.answer, this.basis);
  final AssistantAnswer answer;
  final AssistantBasis basis;
}

final class AssistantAnalysisReply extends AssistantMessage {
  const AssistantAnalysisReply(this.analysis, this.basis);
  final HistoryAnalysis analysis;
  final AssistantBasis basis;

  /// Fewer records than [minRecordsForAnalysis] (AI-FR-07).
  bool get isLimited => basis.recordCount < minRecordsForAnalysis;
}

/// No records to analyse: nothing was sent (AI-FR-07, US-10 AC-2).
final class AssistantNotEnoughData extends AssistantMessage {
  const AssistantNotEnoughData(this.basis);
  final AssistantBasis basis;
}

/// SCR-10: the conversation, the optional vehicle context and the state of
/// the current request (AI-FR-01 … 08).
///
/// The conversation lives only in this object: it is never written to the
/// database, files or logs, and is gone when the screen closes.
class AssistantController extends ChangeNotifier {
  AssistantController({
    required this._assistant,
    required this._services,
    required this._garage,
  });

  final CarAssistant _assistant;
  final GarageServices _services;
  final GarageController _garage;

  final List<AssistantMessage> _messages = [];
  String? _vehicleId;
  VehicleRecordsController? _records;
  bool _isBusy = false;
  AiFailure? _failure;
  Future<void> Function()? _lastRequest;
  bool _isDisposed = false;

  List<AssistantMessage> get messages => List.unmodifiable(_messages);

  /// The chosen vehicle, or `null` for general questions. A vehicle that
  /// was archived or deleted meanwhile is no longer used.
  Vehicle? get vehicle {
    for (final v in _garage.activeVehicles) {
      if (v.id == _vehicleId) return v;
    }
    return null;
  }

  /// A request is running: the loading indicator is shown (NFR-02).
  bool get isBusy => _isBusy;

  /// Why the last request failed, or `null`. It can be retried.
  AiFailure? get failure => _failure;

  bool get isLoadingRecords =>
      vehicle != null && (_records?.isLoading ?? false);
  DataFailure? get recordsFailure => vehicle == null ? null : _records?.failure;

  /// A question can be sent (no request running, records ready).
  bool get canSend => !_isBusy && !isLoadingRecords && recordsFailure == null;

  /// A history analysis can be requested (a vehicle is chosen).
  bool get canAnalyze => canSend && vehicle != null;

  /// The chosen vehicle has no maintenance records: answers are general
  /// (AI-FR-04, US-07 AC-2).
  bool get vehicleHasNoMaintenance =>
      vehicle != null &&
      (_records?.hasLoaded ?? false) &&
      _records!.maintenance.items.isEmpty;

  /// Chooses the vehicle for the next requests, or none.
  void selectVehicle(String? vehicleId) {
    if (_isBusy || vehicleId == _vehicleId) return;
    _records
      ?..removeListener(_notify)
      ..dispose();
    _records = null;
    _vehicleId = vehicleId;
    if (vehicleId != null) {
      _records = VehicleRecordsController(
        services: _services,
        ownerId: _garage.ownerId,
        vehicleId: vehicleId,
      )..addListener(_notify);
    }
    _notify();
  }

  void retryRecords() => _records?.retry();

  AssistantVehicleData? _vehicleData() {
    final v = vehicle;
    final records = _records;
    if (v == null || records == null || !records.hasLoaded) return null;
    return AssistantVehicleData.of(
      v,
      maintenance: records.maintenance.items,
      ledger: records.ledger,
      electricity: AssistantElectricity.of(
        v,
        refuels: records.fuel.items,
        charges: records.charging.items,
      ),
    );
  }

  /// Sends [question] (AI-FR-01). Empty questions are ignored.
  Future<void> ask(String question, {required String languageCode}) async {
    final text = question.trim();
    if (text.isEmpty || !canSend) return;
    final history = _exchanges();
    final data = _vehicleData();
    final basis = data == null
        ? const AssistantBasis.general()
        : AssistantBasis.of(data, usesElectricity: true);
    _messages.add(AssistantQuestion(text));
    await _start(() async {
      final answer = await _assistant.ask(
        question: text,
        history: history,
        vehicle: data,
        languageCode: languageCode,
      );
      _messages.add(AssistantReply(answer, basis));
    });
  }

  /// Analyses the chosen vehicle's history (AI-FR-06/07). Without any
  /// record nothing is sent and the screen says there isn't enough data.
  Future<void> analyze({required String languageCode}) async {
    final data = _vehicleData();
    if (!canAnalyze || data == null) return;
    final basis = AssistantBasis.of(data);
    _messages.add(AssistantAnalysisRequest(basis.vehicleName!));
    if (data.recordCount == 0) {
      _messages.add(AssistantNotEnoughData(basis));
      _notify();
      return;
    }
    await _start(() async {
      final analysis = await _assistant.analyze(
        vehicle: data,
        languageCode: languageCode,
      );
      _messages.add(AssistantAnalysisReply(analysis, basis));
    });
  }

  /// Sends the failed request again (AI-FR-08).
  Future<void> retry() async {
    final request = _lastRequest;
    if (_failure == null || request == null || _isBusy) return;
    await _start(request);
  }

  Future<void> _start(Future<void> Function() request) async {
    _lastRequest = request;
    _isBusy = true;
    _failure = null;
    _notify();
    try {
      await request();
      _lastRequest = null;
    } on AiException catch (e) {
      _failure = e.failure;
    } catch (_) {
      // Any other error ends in a clear message, never a crash (G6).
      _failure = AiFailure.unknown;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// The answered questions of this conversation, oldest first.
  List<AssistantExchange> _exchanges() => [
    for (var i = 0; i + 1 < _messages.length; i++)
      if (_messages[i] case AssistantQuestion(:final text))
        if (_messages[i + 1] case AssistantReply(:final answer))
          AssistantExchange(question: text, answer: answer.text),
  ];

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _messages.clear();
    _records
      ?..removeListener(_notify)
      ..dispose();
    super.dispose();
  }
}
