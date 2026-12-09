import 'package:licoup/src/frontend/shared/ui/lico_loading_indicator.dart';
import 'package:licoup/src/frontend/shared/ui/lico_pane_card.dart';
import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'package:licoup/src/contracts/target_candidate.dart';
import 'package:licoup/src/frontend/binding/effect_listener.dart';
import 'package:licoup/src/frontend/binding/projection_builder.dart';
import 'package:licoup/src/frontend/features/agents/ui/acativa_multi_capsule_section.dart';
import 'package:licoup/src/frontend/features/agents/ui/acativa_renderer_models.dart';
import 'package:licoup/src/frontend/features/agents/ui/acativa_workflow_diagram.dart';
import 'package:licoup/src/frontend/features/agents/ui/messaging/messaging_glass_option_card.dart';
import 'package:licoup/src/frontend/features/agents/ui/messaging/messaging_hover_popover.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/apple_control_metrics.dart';
import 'package:licoup/src/frontend/shared/ui/apple_glass.dart';
import 'package:licoup/src/frontend/shared/ui/continuous_stroke.dart';
import 'package:licoup/src/frontend/shared/ui/lico_motion.dart';
import 'package:licoup/src/frontend/shared/ui/messaging_desktop_tokens.dart';
import 'package:licoup/src/frontend/shared/ui/lico_glass_dialog.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/presentation/agents/acativa_projection.dart';
import 'package:licoup/src/presentation/agents/agents_binding.dart';
import 'package:licoup/src/presentation/agents/agents_effect.dart';
import 'package:licoup/src/presentation/agents/agents_intent.dart';
import 'package:licoup/src/presentation/agents/agents_projection.dart';
import 'package:licoup/src/presentation/conversation/conversation_binding.dart';
import 'package:licoup/src/presentation/conversation/conversation_projection.dart';
import 'package:licoup/src/frontend/shared/ui/lico_radius.dart';

/// Shared height for the strategy selector and the import button.
const double kAcativaToolbarControlHeight = 36;

/// Shared corner radius for the toolbar controls and the workflow card.
const double kAcativaToolbarControlRadius =
    AppleControlMetrics.controlCornerRadius;

/// Fixed viewport for the expanded workflow diagram inside the card.
const double kAcativaWorkflowExpandedHeight = 360;

Future<void> showAcativaDialog(
  BuildContext context, {
  required ConversationBinding conversation,
  required AgentsBinding agents,
  String initialRevision = '',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.14),
    builder: (context) => ProjectionBuilder<AgentsProjection, AgentsProjection>(
      source: agents.projection,
      select: (projection) => projection,
      builder: (context, agentsProjection) =>
          ProjectionBuilder<
            CanonicalConversationProjection,
            CanonicalConversationProjection
          >(
            source: conversation.canonicalEvents,
            select: (projection) => projection,
            builder: (context, canonical) => _AcativaDialog(
              agents: agents,
              agentsProjection: agentsProjection,
              canonical: canonical,
              initialRevision: initialRevision,
            ),
          ),
    ),
  );
}

final class _AcativaDialog extends StatefulWidget {
  const _AcativaDialog({
    required this.agents,
    required this.agentsProjection,
    required this.canonical,
    required this.initialRevision,
  });

  final AgentsBinding agents;
  final AgentsProjection agentsProjection;
  final CanonicalConversationProjection canonical;
  final String initialRevision;

  @override
  State<_AcativaDialog> createState() => _AcativaDialogState();
}

final class _AcativaDialogState extends State<_AcativaDialog> {
  final Map<String, List<DailyConversationAgentAssignment>> _assignments = {};
  String _loadedRevision = '';
  String _validationError = '';
  String _refreshedCatalogKey = '';
  bool _draftDirty = false;
  bool _savePending = false;

  bool get _zh => Localizations.localeOf(context).languageCode == 'zh';
  String _copy(String zh, String en) => _zh ? zh : en;
  AcativaProjection get _adaptive => widget.agentsProjection.acativa;

  List<TargetCandidate> get _targets =>
      agentOrchestrationCommanderTargets(widget.agentsProjection.targetDetails);

  @override
  void initState() {
    super.initState();
    _synchronizeFromProjection(force: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.agents.intents.send(
        InitializeAcativa(initialRevision: widget.initialRevision),
      );
    });
  }

  @override
  void didUpdateWidget(_AcativaDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.agentsProjection.acativa != _adaptive ||
        oldWidget.canonical != widget.canonical) {
      _synchronizeFromProjection();
    }
  }

  void _synchronizeFromProjection({bool force = false}) {
    _syncDraft(force: force);
    _refreshSelectedModelCatalogs();
  }

  void _syncDraft({bool force = false}) {
    final inspection = _adaptive.inspection;
    final revision = _adaptive.selectedRevision;
    if (inspection == null || revision.isEmpty) return;
    if (!force && (_draftDirty || _loadedRevision == revision)) return;
    final targets = _targets;
    _assignments
      ..clear()
      ..addEntries(
        inspection.slots
            .where((slot) => slot.kind == 'actor')
            .map((slot) => MapEntry(slot.id, _assignmentFor(slot, targets))),
      );
    _loadedRevision = revision;
    _draftDirty = false;
    _validationError = '';
  }

  List<DailyConversationAgentAssignment> _assignmentFor(
    AcativaSlotProjection slot,
    List<TargetCandidate> targets,
  ) {
    final bindings = _adaptive.inspection!.assignmentsFor(slot.id);
    final assignments = <DailyConversationAgentAssignment>[];
    for (var index = 0; index < bindings.length; index += 1) {
      final binding = bindings[index];
      final target = _targetById(targets, binding.agentId);
      if (target == null) continue;
      final models = agentOrchestrationCommanderModels(target);
      final model = binding.modelId.trim().isNotEmpty
          ? binding.modelId.trim()
          : (models.isEmpty ? '' : models.first);
      final effort = binding.reasoningEffort.trim().isNotEmpty
          ? binding.reasoningEffort.trim()
          : agentOrchestrationDefaultReasoningEffortForModel(target, model);
      assignments.add(
        DailyConversationAgentAssignment(
          id: 'strategy-${slot.id}-$index-${target.target}',
          agentId: target.target,
          modelName: model,
          reasoningEffort: effort,
        ),
      );
    }
    return assignments;
  }

  TargetCandidate? _targetById(Iterable<TargetCandidate> targets, String id) {
    for (final target in targets) {
      if (target.target == id) return target;
    }
    return null;
  }

  void _refreshSelectedModelCatalogs() {
    final targetIds = <String>{};
    final inspection = _adaptive.inspection;
    if (inspection != null) {
      for (final binding in inspection.assignments) {
        final id = binding.agentId.trim();
        if (id.isNotEmpty) targetIds.add(id);
      }
    }
    final ids = targetIds.toList()..sort();
    final catalogKey = ids.join('\u0000');
    if (catalogKey == _refreshedCatalogKey) return;
    _refreshedCatalogKey = catalogKey;
    if (ids.isNotEmpty) {
      widget.agents.intents.send(RefreshAcativaModelCatalogs(agentIds: ids));
    }
  }

  bool _isRefreshingModelCatalog(String agentId) =>
      _adaptive.agent(agentId)?.refreshingModelCatalog ?? false;

  void _requestModelCatalog(String agentId) {
    widget.agents.intents.send(
      RefreshAcativaModelCatalogs(agentIds: [agentId]),
    );
  }

  void _renameRoleSlot(String slotId, String title) {
    final revision = _adaptive.selectedRevision;
    if (revision.isEmpty || title.trim().isEmpty) return;
    widget.agents.intents.send(
      RenameAcativaRoleSlot(revision, slotId, title.trim()),
    );
  }

  void _deleteRoleSlot(String slotId) {
    final revision = _adaptive.selectedRevision;
    if (revision.isEmpty) return;
    widget.agents.intents.send(DeleteAcativaRoleSlot(revision, slotId));
  }

  void _deleteSelectedDefinition() {
    final revision = _adaptive.selectedRevision;
    if (revision.isEmpty) return;
    widget.agents.intents.send(DeleteAcativaDefinition(revision));
  }

  Future<void> _confirmDeleteSelectedDefinition() async {
    final revision = _adaptive.selectedRevision;
    if (revision.isEmpty) return;
    final name = _selectedDefinition()?.name ?? revision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.licoColors;
        return AlertDialog(
          backgroundColor: colors.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LicoRadius.card),
          ),
          title: Text(
            _copy('删除策略', 'Delete strategy'),
            style: TextStyle(color: colors.text, fontSize: 15),
          ),
          content: Text(
            _copy('确定删除策略「$name」吗？', 'Delete strategy "$name"?'),
            style: TextStyle(color: colors.textSecondary, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(_copy('取消', 'Cancel')),
            ),
            TextButton(
              key: const Key('acativa-delete-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                _copy('删除', 'Delete'),
                style: TextStyle(color: colors.error),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed ?? false) {
      _deleteSelectedDefinition();
    }
  }

  Future<void> _importPackage() async {
    const zip = XTypeGroup(label: 'ZIP', extensions: ['zip']);
    final file = await openFile(acceptedTypeGroups: const [zip]);
    if (file == null) return;
    _loadedRevision = '';
    _draftDirty = false;
    widget.agents.intents.send(ImportAcativaPackage(file.path));
  }

  void _selectDefinition(String revision) {
    _loadedRevision = '';
    _draftDirty = false;
    widget.agents.intents.send(SelectAcativaDefinition(revision));
  }

  void _setAssignments(
    String slotId,
    List<DailyConversationAgentAssignment> values,
  ) {
    setState(() {
      _draftDirty = true;
      _validationError = '';
      _assignments[slotId] = List<DailyConversationAgentAssignment>.from(
        values,
      );
    });
  }

  void _save() {
    final inspection = _adaptive.inspection;
    if (inspection == null) return;
    final missing = inspection.slots
        .where((slot) => slot.kind == 'actor' && slot.required)
        .where((slot) => _assignments[slot.id]?.isNotEmpty != true)
        .toList(growable: false);
    if (missing.isNotEmpty) {
      setState(() {
        _validationError = _copy(
          '请为每个必需角色选择一个可调用 Agent。',
          'Choose one callable Agent for every required role.',
        );
      });
      return;
    }
    setState(() {
      _savePending = true;
      _validationError = '';
    });
    widget.agents.intents.send(
      SaveAcativaActorBindings(
        assignments: [
          for (final slot in inspection.slots.where(
            (slot) => slot.kind == 'actor',
          ))
            for (
              var index = 0;
              index < (_assignments[slot.id]?.length ?? 0);
              index += 1
            )
              AcativaAssignmentIntent(
                slotId: slot.id,
                ordinal: index,
                agentId: _assignments[slot.id]![index].agentId,
                modelId: _assignments[slot.id]![index].modelName,
                reasoningEffort: _assignments[slot.id]![index].reasoningEffort,
              ),
        ],
      ),
    );
  }

  void _handleEffect(AgentsEffect effect) {
    if (!mounted || !_savePending) return;
    switch (effect) {
      case AcativaSaveCompleted():
        _savePending = false;
        Navigator.of(context).pop();
      case AcativaActionRejected(:final reasonCode):
        setState(() {
          _savePending = false;
          _validationError = reasonCode;
        });
      case AgentSelectionRejected() || AgentWorkingDirectorySelectionRejected():
        break;
    }
  }

  String _slotTitle(AcativaSlotProjection slot) {
    final label = slot.label.trim();
    if (label.isNotEmpty) return label;
    return slot.id;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final strings = LicoStrings.of(context);
    final inspection = _adaptive.inspection;
    final actorSlots = inspection?.slots
        .where((slot) => slot.kind == 'actor')
        .toList(growable: false);
    return EffectListener<AgentsEffect>(
      source: widget.agents.effects,
      onEffect: _handleEffect,
      child: LicoGlassDialog(
        key: const Key('acativa-dialog'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Acativa',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: strings.close,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.line),
              Expanded(
                child: ListView(
                  key: const Key('main-agent-settings'),
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: _strategySelector(colors)),
                        const SizedBox(width: 12),
                        SizedBox.square(
                          dimension: kAcativaToolbarControlHeight,
                          child: IconButton(
                            key: const Key('acativa-import-button'),
                            tooltip: _copy('导入策略', 'Import strategy'),
                            onPressed: _adaptive.busy ? null : _importPackage,
                            style: _toolbarIconButtonStyle(colors),
                            icon: Icon(
                              Icons.file_upload_outlined,
                              size: 18,
                              color: colors.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox.square(
                          dimension: kAcativaToolbarControlHeight,
                          child: IconButton(
                            key: const Key('acativa-delete-button'),
                            tooltip: _copy('删除策略', 'Delete strategy'),
                            onPressed:
                                _adaptive.busy ||
                                    _adaptive.selectedRevision.isEmpty
                                ? null
                                : _confirmDeleteSelectedDefinition,
                            style: _toolbarIconButtonStyle(colors),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _AcativaWorkflowCard(inspection: inspection),
                    if (_adaptive.busy) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        minHeight: 2,
                        color: colors.selectionInk,
                        backgroundColor: colors.line.withValues(alpha: 0.25),
                      ),
                    ],
                    if (_adaptive.error.isNotEmpty ||
                        _validationError.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        _validationError.isNotEmpty
                            ? _validationError
                            : _adaptive.error,
                        key: const Key('acativa-error'),
                        style: TextStyle(color: colors.error),
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (_adaptive.definitions.isEmpty)
                      Text(
                        _copy(
                          '尚未导入策略。请先导入 ZIP 配置包。',
                          'No strategies yet. Import a ZIP package first.',
                        ),
                        style: TextStyle(color: colors.textMuted),
                      )
                    else if (actorSlots == null || actorSlots.isEmpty)
                      Text(
                        _copy(
                          '当前策略没有需要配置的 Agent 角色。',
                          'This strategy has no Agent roles to configure.',
                        ),
                        style: TextStyle(color: colors.textMuted),
                      )
                    else
                      for (
                        var index = 0;
                        index < actorSlots.length;
                        index++
                      ) ...[
                        AcativaMultiCapsuleSection(
                          title: _slotTitle(actorSlots[index]),
                          keyPrefix: 'acativa-${actorSlots[index].id}',
                          idPrefix: 'strategy-${actorSlots[index].id}',
                          assignments:
                              _assignments[actorSlots[index].id] ?? const [],
                          modelDisplayNames: inspection!.modelDisplayNames,
                          targets: _targets,
                          onChanged: (values) =>
                              _setAssignments(actorSlots[index].id, values),
                          isRefreshingAgentCatalog: _isRefreshingModelCatalog,
                          onAgentCatalogRequested: _requestModelCatalog,
                          onRenameRole: (title) =>
                              _renameRoleSlot(actorSlots[index].id, title),
                          onDeleteRole: () =>
                              _deleteRoleSlot(actorSlots[index].id),
                        ),
                        if (index != actorSlots.length - 1)
                          const SizedBox(height: 16),
                      ],
                  ],
                ),
              ),
              Divider(height: 1, color: colors.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(strings.cancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('main-agent-save'),
                      onPressed: _adaptive.busy || _adaptive.inspection == null
                          ? null
                          : _save,
                      child: _savePending
                          ? const SizedBox.square(
                              dimension: 14,
                              child: LicoLoadingIndicator(strokeWidth: 2),
                            )
                          : Text(strings.save),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _strategySelector(LicoThemeColors colors) {
    final empty = _adaptive.definitions.isEmpty;
    final selected = _selectedDefinition();
    final emptyLabel = _copy(
      '尚未导入策略。请先导入 ZIP 配置包。',
      'No strategies yet. Import a ZIP package first.',
    );
    final label = empty
        ? emptyLabel
        : (selected == null
              ? _copy('策略', 'Strategy')
              : '${selected.name} · ${selected.version}');
    final radius = BorderRadius.circular(kAcativaToolbarControlRadius);
    final menuRadius = BorderRadius.circular(
      AppleControlMetrics.menuCornerRadius,
    );
    return SizedBox(
      key: empty ? null : const Key('acativa-definition'),
      height: kAcativaToolbarControlHeight,
      child: MessagingHoverPopover(
        wrapInGlass: false,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(0, 4),
        maxHeight: MessagingDesktopMetrics.composerOptionPopoverMaxHeight,
        borderRadius: menuRadius,
        cardBuilder: (context, close) {
          return MessagingGlassOptionCard(
            borderRadius: menuRadius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (empty)
                  MessagingGlassMenuItem(label: emptyLabel, enabled: false)
                else
                  for (final definition in _adaptive.definitions)
                    MessagingGlassMenuItem(
                      key: Key('acativa-option-${definition.revision}'),
                      label: '${definition.name} · ${definition.version}',
                      selected:
                          definition.revision == _adaptive.selectedRevision,
                      onTap: _adaptive.busy
                          ? null
                          : () {
                              close();
                              _selectDefinition(definition.revision);
                            },
                    ),
              ],
            ),
          );
        },
        triggerBuilder:
            (context, {required open, required toggle, required close}) {
              return SizedBox.expand(
                child: AppleGlassSurface(
                  borderRadius: radius,
                  focused: open,
                  child: InkWell(
                    onTap: toggle,
                    borderRadius: radius,
                    mouseCursor: SystemMouseCursors.click,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                label,
                                key: empty
                                    ? const Key('acativa-empty-catalog')
                                    : null,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: empty || selected == null
                                      ? colors.textMuted
                                      : colors.text,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.expand_more,
                            size: 18,
                            color: colors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
      ),
    );
  }

  AcativaDefinitionProjection? _selectedDefinition() {
    for (final definition in _adaptive.definitions) {
      if (definition.revision == _adaptive.selectedRevision) {
        return definition;
      }
    }
    return null;
  }
}

ButtonStyle _toolbarIconButtonStyle(LicoThemeColors colors) {
  return IconButton.styleFrom(
    foregroundColor: colors.text,
    minimumSize: const Size(
      kAcativaToolbarControlHeight,
      kAcativaToolbarControlHeight,
    ),
    maximumSize: const Size(
      kAcativaToolbarControlHeight,
      kAcativaToolbarControlHeight,
    ),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    side: BorderSide(color: colors.line, width: 0.5),
    shape: ContinuousRoundedBorder(
      borderRadius: BorderRadius.circular(kAcativaToolbarControlRadius),
    ),
  );
}

final class _AcativaWorkflowCard extends StatefulWidget {
  const _AcativaWorkflowCard({required this.inspection});

  final AcativaInspectionProjection? inspection;

  @override
  State<_AcativaWorkflowCard> createState() => _AcativaWorkflowCardState();
}

final class _AcativaWorkflowCardState extends State<_AcativaWorkflowCard> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final enabled = widget.inspection != null;
    final radius = BorderRadius.circular(kAcativaToolbarControlRadius);
    return DecoratedBox(
      decoration: continuousHairlineDecoration(
        color: (colors.isDark
            ? LicoPaneGlass.contentInnerCardFill
            : colors.surfaceLow),
        borderRadius: radius,
        stroke: colors.line,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: const Key('acativa-workflow'),
              onTap: enabled
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      size: 16,
                      color: enabled ? colors.text : colors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        zh ? '工作流程' : 'Workflow',
                        style: TextStyle(
                          color: enabled ? colors.text : colors.textMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      _expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: colors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: LicoMotion.medium,
              curve: LicoMotion.decelerate,
              alignment: Alignment.topCenter,
              child: _expanded && widget.inspection != null
                  ? SizedBox(
                      height: kAcativaWorkflowExpandedHeight,
                      child: AcativaWorkflowDiagram(
                        inspection: widget.inspection!,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
