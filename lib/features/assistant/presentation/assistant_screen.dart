import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/formatting/text_direction.dart';
import '../../../shared/presentation/ai_messages.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../vehicles/application/garage_controller.dart';
import '../../vehicles/application/garage_services.dart';
import '../application/assistant_controller.dart';
import '../domain/assistant.dart';
import '../../../app/motion.dart';

/// SCR-10 – AI Assistant and History Analysis (AI-FR-01 … 10, W-10).
///
/// The disclaimer, an optional vehicle for context, the conversation, the
/// question field and "Analyse history". Every answer is labelled as
/// guidance, not a diagnosis, with what it is based on. The conversation is
/// in memory only and is gone when the screen closes (AI-FR-09).
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.garage,
    required this.services,
  });

  final GarageController garage;
  final GarageServices services;

  static Route<void> route({
    required GarageController garage,
    required GarageServices services,
  }) => MaterialPageRoute<void>(
    builder: (_) => AssistantScreen(garage: garage, services: services),
  );

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  late final AssistantController _controller = AssistantController(
    assistant: widget.services.assistant!,
    services: widget.services,
    garage: widget.garage,
  );
  final TextEditingController _question = TextEditingController();
  final ScrollController _scroll = ScrollController();
  int _shownMessages = 0;

  /// Messages that already faded in, so scrolling back does not repeat it.
  final Set<AssistantMessage> _shown = Set.identity();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_scrollToEndOnNewMessage);
  }

  @override
  void dispose() {
    _controller.dispose();
    _question.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEndOnNewMessage() {
    final count = _controller.messages.length;
    final busy = _controller.isBusy;
    if (count == _shownMessages && !busy) return;
    _shownMessages = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (AppMotion.isReduced(context)) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String get _language => Localizations.localeOf(context).languageCode;

  void _send() {
    final text = _question.text;
    if (text.trim().isEmpty || !_controller.canSend) return;
    _question.clear();
    _controller.ask(text, languageCode: _language);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.assistantTitle)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_controller, widget.garage]),
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: ListView(
                  key: const Key('assistant.conversation'),
                  controller: _scroll,
                  padding: const EdgeInsets.all(AppSpacing.page),
                  children: [
                    ContentWidth(child: _header(context, l10n)),
                    for (final message in _controller.messages)
                      ContentWidth(
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: ContentFade(
                            phase: message,
                            fadeOnFirstBuild: _shown.add(message),
                            child: _MessageView(message: message),
                          ),
                        ),
                      ),
                    if (_controller.isBusy)
                      ContentWidth(
                        child: _Thinking(label: l10n.assistantThinking),
                      ),
                    if (_controller.failure != null)
                      ContentWidth(child: _failure(l10n)),
                  ],
                ),
              ),
              ContentWidth(child: _composer(context, l10n)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppLocalizations l10n) {
    final vehicles = widget.garage.activeVehicles;
    final selected = _controller.vehicle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.info(
          key: const Key('assistant.disclaimer'),
          message: l10n.assistantDisclaimer,
          icon: Icons.info_outline,
        ),
        const SizedBox(height: AppSpacing.lg),
        // Rebuilt when the selection changes, because the field only reads
        // its initial value.
        KeyedSubtree(
          key: ValueKey(selected?.id),
          child: DropdownButtonFormField<String?>(
            key: const Key('assistant.vehicle'),
            initialValue: selected?.id,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.assistantVehicleLabel),
            onChanged: _controller.isBusy ? null : _controller.selectVehicle,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  l10n.assistantNoVehicle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final v in vehicles)
                DropdownMenuItem<String?>(
                  value: v.id,
                  child: Text(
                    '${v.displayName} (${v.details.year})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ..._vehicleStatus(l10n),
        AppSecondaryButton(
          key: const Key('assistant.analyze'),
          label: l10n.assistantAnalyze,
          icon: Icons.insights_outlined,
          onPressed: _controller.canAnalyze
              ? () => _controller.analyze(languageCode: _language)
              : null,
        ),
        if (selected == null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.assistantAnalyzeHint,
            key: const Key('assistant.analyzeHint'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (_controller.messages.isEmpty && !_controller.isBusy) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(
            l10n.assistantEmpty,
            key: const Key('assistant.empty'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _vehicleStatus(AppLocalizations l10n) {
    if (_controller.isLoadingRecords) {
      return [
        _Thinking(label: l10n.assistantLoadingRecords),
        const SizedBox(height: AppSpacing.md),
      ];
    }
    final failure = _controller.recordsFailure;
    if (failure != null) {
      return [
        MessageBanner.error(
          key: const Key('assistant.recordsError'),
          message: l10n.assistantRecordsFailed(
            l10n.dataFailureMessage(failure),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppSecondaryButton(
          key: const Key('assistant.recordsRetry'),
          label: l10n.commonRetry,
          icon: Icons.refresh,
          onPressed: _controller.retryRecords,
        ),
        const SizedBox(height: AppSpacing.md),
      ];
    }
    if (_controller.vehicleHasNoMaintenance) {
      return [
        MessageBanner.info(
          key: const Key('assistant.noMaintenance'),
          message: l10n.assistantNoMaintenance,
          icon: Icons.history_toggle_off,
        ),
        const SizedBox(height: AppSpacing.md),
      ];
    }
    return const [];
  }

  Widget _failure(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.error(
          key: const Key('assistant.error'),
          message: l10n.assistantFailed(
            l10n.aiFailureMessage(_controller.failure!),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppSecondaryButton(
          key: const Key('assistant.retry'),
          label: l10n.commonRetry,
          icon: Icons.refresh,
          onPressed: _controller.retry,
        ),
      ],
    ),
  );

  Widget _composer(BuildContext context, AppLocalizations l10n) {
    final enabled = _controller.canSend;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('assistant.question'),
              controller: _question,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: l10n.assistantQuestionLabel,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ListenableBuilder(
            listenable: _question,
            builder: (context, _) => IconButton.filled(
              key: const Key('assistant.send'),
              tooltip: l10n.assistantSend,
              constraints: const BoxConstraints.tightFor(
                width: AppSizes.buttonHeight,
                height: AppSizes.buttonHeight,
              ),
              onPressed: enabled && _question.text.trim().isNotEmpty
                  ? _send
                  : null,
              // Mirrored in RTL by the icon itself.
              icon: const Icon(Icons.send),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small inline progress indicator with a label.
class _Thinking extends StatelessWidget {
  const _Thinking({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Semantics(
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: Row(
            key: const Key('assistant.loading'),
            children: [
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.message});

  final AssistantMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (message) {
      AssistantQuestion(:final text) => _UserBubble(text: text),
      AssistantAnalysisRequest(:final vehicleName) => _UserBubble(
        text: l10n.assistantAnalysisRequest(vehicleName),
      ),
      AssistantReply(:final answer, :final basis) => _ReplyCard(
        key: const Key('assistant.answer'),
        basis: basis,
        children: [
          // The answer is in the question's language, which may differ
          // from the UI: its own text sets its direction (an English answer
          // in the Hebrew UI is left-to-right, its "." at the end).
          SelectableText(
            answer.text,
            textDirection: textDirectionOf(
              answer.text,
              fallback: Directionality.of(context),
            ),
          ),
          if (!basis.isGeneral && basis.maintenanceCount == 0) ...[
            const SizedBox(height: AppSpacing.md),
            MessageBanner.info(
              key: const Key('assistant.generalAnswer'),
              message: l10n.assistantGeneralAnswerNote,
              icon: Icons.history_toggle_off,
            ),
          ],
          if (answer.safetyConcern) ...[
            const SizedBox(height: AppSpacing.md),
            MessageBanner.info(
              key: const Key('assistant.safety'),
              message: l10n.assistantSafetyNotice,
              icon: Icons.health_and_safety_outlined,
            ),
          ],
        ],
      ),
      final AssistantAnalysisReply reply => _ReplyCard(
        key: const Key('assistant.analysis'),
        basis: reply.basis,
        title: l10n.assistantAnalysisTitle,
        children: [
          if (reply.isLimited) ...[
            MessageBanner.info(
              key: const Key('assistant.limited'),
              message: l10n.assistantLimited(reply.basis.recordCount),
              icon: Icons.info_outline,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          ..._analysis(context, l10n, reply.analysis),
        ],
      ),
      AssistantNotEnoughData() => MessageBanner.info(
        key: const Key('assistant.notEnoughData'),
        message: l10n.assistantNotEnoughData,
        icon: Icons.info_outline,
      ),
    };
  }

  List<Widget> _analysis(
    BuildContext context,
    AppLocalizations l10n,
    HistoryAnalysis a,
  ) => [
    if (a.isEmpty) Text(l10n.assistantNothingFound),
    _Section(title: l10n.assistantRepeats, items: a.repeats),
    _Section(title: l10n.assistantUnusualCosts, items: a.unusualCosts),
    _Section(title: l10n.assistantObservations, items: a.observations),
    _Section(title: l10n.assistantSuggestions, items: a.suggestions),
    if (a.limitations != null) ...[
      const SizedBox(height: AppSpacing.sm),
      MessageBanner.info(
        key: const Key('assistant.limitations'),
        message: a.limitations!,
        icon: Icons.info_outline,
      ),
    ],
  ];
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Semantics(
          label: AppLocalizations.of(context).assistantQuestionLabel,
          child: Container(
            key: const Key('assistant.userMessage'),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            // The question may be in another language than the UI: its own
            // text sets its direction, so "?" stays at the end of an English
            // question in the Hebrew UI and vice versa.
            child: Text(
              text,
              textDirection: textDirectionOf(
                text,
                fallback: Directionality.of(context),
              ),
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
          ),
        ),
      ),
    );
  }
}

/// An answer or analysis: the guidance label, the content and the basis.
class _ReplyCard extends StatelessWidget {
  const _ReplyCard({
    super.key,
    required this.basis,
    required this.children,
    this.title,
  });

  final AssistantBasis basis;
  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: RecordTag(
                key: const Key('assistant.guidanceTag'),
                label: l10n.assistantGuidanceTag,
                icon: Icons.auto_awesome_outlined,
                emphasis: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (title != null) ...[
              Semantics(
                header: true,
                child: Text(title!, style: theme.textTheme.titleMedium),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            ...children,
            const SizedBox(height: AppSpacing.md),
            Text(
              _basisText(l10n, basis),
              key: const Key('assistant.basis'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _basisText(AppLocalizations l10n, AssistantBasis basis) {
    if (basis.isGeneral) return l10n.assistantBasisGeneral;
    final text = l10n.assistantBasisVehicle(
      basis.vehicleName!,
      l10n.assistantMaintenanceCount(basis.maintenanceCount),
      [
        l10n.assistantCostCount(basis.costCount),
        if (basis.usesElectricity) l10n.assistantBasisCharging,
      ].join(' · '),
    );
    final period = basis.period;
    if (period == null) return text;
    return '$text ${l10n.assistantBasisPeriod(l10n.formatDate(period.$1), l10n.formatDate(period.$2))}';
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleSmall),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(child: Text('•  ')),
                  Expanded(child: SelectableText(item)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
