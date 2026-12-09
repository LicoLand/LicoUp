import 'dart:async';

import 'package:path/path.dart' as p;

import 'package:licoup/src/application/features/agents/conversation/agent_conversation_read_only_policy.dart';
import 'package:licoup/src/application/features/agents/conversation/conversation_session_state_controller.dart';
import 'package:licoup/src/application/features/agents/conversation/conversation_working_directory_fallback.dart';
import 'package:licoup/src/application/features/agents/policy/conversation_session_index.dart';
import 'package:licoup/src/application/features/agents/workspace/agent_workspace_coordinator.dart';
import 'package:licoup/src/contracts/agent_conversation_models.dart';
import 'package:licoup/src/contracts/client_conversation_models.dart';
import 'package:licoup/src/contracts/agent_dispatch_lane.dart';
import 'package:licoup/src/contracts/target_candidate.dart';

const int _conversationMessagePageSize = 20;

/// Desktop history paging plus user-driven session and agent selection.
mixin AgentConversationSessionController
    on AgentWorkspaceCoordinator, AgentConversationSessionStateController {
  Future<void>? _groupHydration;
  int _groupHydrationGeneration = -1;

  void selectGroupConversationHistory(String conversationId) {
    final previous = groupNativeSessions.conversationId;
    groupNativeSessions.select(conversationId);
    stopConversationRefreshScheduling();
    if (previous != conversationId) {
      selectedConversationSessionId = '';
      agentWorkspaceNotifyConversationStructureChanged();
      agentWorkspaceNotifyStateChanged();
    }
  }

  Future<void> hydrateGroupConversationSessions(
    ClientConversation conversation,
  ) {
    if (agentWorkspaceMobileRuntime || agentWorkspaceDisposed) {
      return Future.value();
    }
    groupNativeSessions.synchronize(conversation);
    if (conversation.group &&
        selectedConversationSessionId.isNotEmpty &&
        groupNativeSessions.resolve(
              selectedConversationAgentId,
              selectedConversationSessionId,
            ) ==
            null) {
      selectedConversationSessionId = '';
    }
    return _readGroupNativeSessions();
  }

  Future<void> refreshGroupConversationSessions() {
    if (groupNativeSessions.conversationId.isEmpty || agentWorkspaceDisposed) {
      return Future.value();
    }
    // A refresh joins the current group's read. Advancing its generation here
    // would discard useful results and start four more native readers while
    // the original workers are still consuming CPU and disk bandwidth.
    if (_groupHydrationGeneration == groupNativeSessions.generation &&
        _groupHydration != null) {
      return _groupHydration!;
    }
    groupNativeSessions.generation++;
    return _readGroupNativeSessions(refresh: true);
  }

  Future<void> _readGroupNativeSessions({bool refresh = false}) {
    final generation = groupNativeSessions.generation;
    if (_groupHydrationGeneration == generation && _groupHydration != null) {
      return _groupHydration!;
    }
    final pending =
        (refresh ? groupNativeSessions.identities : groupNativeSessions.missing)
            .toList(growable: false);
    if (pending.isEmpty) {
      agentWorkspaceNotifyConversationStructureChanged();
      agentWorkspaceNotifyStateChanged();
      return Future.value();
    }
    _groupHydrationGeneration = generation;
    // The loading spinner belongs to the initial empty load. A refresh over an
    // already-listed catalog reads silently instead of blanking the sidebar.
    groupNativeSessions.loading = groupNativeSessions.sessionsByAgent.isEmpty;
    agentWorkspaceNotifyConversationStructureChanged();
    agentWorkspaceNotifyStateChanged();
    var cursor = 0;
    bool current() =>
        !agentWorkspaceDisposed && generation == groupNativeSessions.generation;
    Future<void> worker() async {
      while (current() && cursor < pending.length) {
        final identity = pending[cursor++];
        try {
          final page = await readConversationSessionPage(
            identity.agentId,
            sessionId: identity.nativeSessionId,
            offset: 0,
            pageSize: 1,
            messageLimit: _conversationMessagePageSize,
          );
          if (!current()) {
            return;
          }
          var exact = page.sessions
              .where(
                (session) =>
                    session.agentId == identity.agentId &&
                    session.nativeSessionId == identity.nativeSessionId,
              )
              .firstOrNull;
          final previous = groupNativeSessions.resolve(
            identity.agentId,
            identity.nativeSessionId,
          );
          if (exact != null &&
              previous != null &&
              previous.messages.isNotEmpty) {
            exact = await _mergeLatestConversationMessagePage(
              identity.agentId,
              previous,
              exact,
            );
          }
          if (!current()) {
            return;
          }
          if (exact == null) {
            groupNativeSessions.failed(generation, identity);
          }
          if (exact != null &&
              groupNativeSessions.put(generation, identity, exact)) {
            agentWorkspaceNotifyConversationStructureChanged();
            agentWorkspaceNotifyStateChanged();
          }
        } catch (_) {
          // Preserve the binding as retryable, without a guessed metadata row.
          groupNativeSessions.failed(generation, identity);
        }
      }
    }

    final operation =
        Future.wait([
          for (var i = 0; i < pending.length && i < 4; i++) worker(),
        ]).then<void>((_) {
          if (current()) {
            groupNativeSessions.loading = false;
            _groupHydration = null;
            agentWorkspaceNotifyConversationStructureChanged();
            agentWorkspaceNotifyStateChanged();
          }
        });
    _groupHydration = operation;
    return operation;
  }

  void selectGroupConversationSession(
    String conversationId,
    String agentId,
    String sessionId,
  ) {
    if (groupNativeSessions.conversationId != conversationId) {
      return;
    }
    final session = groupNativeSessions.resolve(agentId, sessionId);
    if (session == null) {
      return;
    }
    selectedConversationAgentId = agentId;
    selectConversationSession(session.id);
  }

  bool _canApplyAgentBrowseRequest(String agentId, int sequence) =>
      groupNativeSessions.conversationId.isEmpty &&
      canApplyConversationRequest(agentId, sequence);

  @override
  Future<bool> refreshConversationCatalogInternal(
    String agentId, {
    required bool foreground,
  }) async {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      if (foreground) {
        await refreshGroupConversationSessions();
      }
      return false;
    }
    if (agentId.isEmpty ||
        agentWorkspaceMobileRuntime ||
        conversationSessionLoadingTargets.contains(agentId)) {
      return false;
    }
    final activeKey = (
      agentId: agentId,
      sessionId: conversationCatalogRefreshKey,
    );
    if (foreground) {
      if (!conversationActiveRefreshTargets.add(activeKey)) {
        return false;
      }
    } else if (!conversationBackgroundRefreshTargets.add(agentId)) {
      return false;
    }
    if (!foreground &&
        !conversationSessionsByAgent.containsKey(agentId) &&
        !agentWorkspaceDisposed) {
      // The row skeleton covers background catalog loads too — publish the
      // loading target so the native catalog projection marks the Agent.
      agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
      agentWorkspaceNotifyStateChanged();
    }

    final sequence = beginConversationRequest();
    try {
      final page = await readConversationSessionPage(
        agentId,
        offset: 0,
        pageSize: conversationSessionPageSize,
      );
      if (!_canApplyAgentBrowseRequest(agentId, sequence)) {
        return false;
      }
      return conversationCommitCatalog(
        agentId,
        page,
        replaceAll: false,
        updateStatus: false,
      );
    } catch (_) {
      // Timer-driven refresh is silent. A later foreground request may repair
      // the stale local projection.
      return false;
    } finally {
      if (foreground) {
        conversationActiveRefreshTargets.remove(activeKey);
      } else {
        conversationBackgroundRefreshTargets.remove(agentId);
        if (!conversationSessionsByAgent.containsKey(agentId) &&
            !agentWorkspaceDisposed) {
          // A failed first-page refresh leaves no catalog commit to repaint
          // the row — clear the skeleton explicitly.
          agentWorkspaceNotifyConversationStructureChanged(
            activeChanged: false,
          );
          agentWorkspaceNotifyStateChanged();
        }
      }
    }
  }

  @override
  Future<bool> refreshActiveConversationSessionInternal(
    String agentId,
    String sessionId,
  ) async {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      if (selectedConversationAgentId == agentId &&
          groupNativeSessions.resolve(agentId, sessionId) != null) {
        await _loadSelectedConversationMessagePage(earlier: false);
      }
      return false;
    }
    final key = (agentId: agentId, sessionId: sessionId);
    if (!conversationActiveRefreshTargets.add(key)) {
      return false;
    }
    final sequence = beginConversationRequest();
    var exactSessionFound = false;
    try {
      final page = await readConversationSessionPage(
        agentId,
        sessionId: sessionId,
        offset: 0,
        pageSize: 1,
        messageLimit: _conversationMessagePageSize,
      );
      AgentConversationSession? refreshed;
      for (final session in page.sessions) {
        if (session.id == sessionId ||
            session.nativeSessionId.trim() == sessionId) {
          refreshed = session;
          break;
        }
      }
      if (refreshed == null) {
        return false;
      }
      exactSessionFound = true;
      if (!_canApplyAgentBrowseRequest(agentId, sequence)) {
        return false;
      }
      final previous = conversationSessionsByAgent[agentId] ?? const <Never>[];
      final refreshedNativeSessionId = refreshed.nativeSessionId.trim();
      final previousExact = previous
          .where(
            (session) =>
                session.nativeSessionId.trim() == refreshedNativeSessionId,
          )
          .firstOrNull;
      if (previousExact != null && previousExact.messages.isNotEmpty) {
        refreshed = await _mergeLatestConversationMessagePage(
          agentId,
          previousExact,
          refreshed,
        );
      }
      if (!_canApplyAgentBrowseRequest(agentId, sequence)) return false;
      final next = insertConversationSessionByUpdatedAt(previous, refreshed);
      if (conversationSessionListsEquivalent(previous, next)) {
        return false;
      }
      return conversationCommitCatalog(
        agentId,
        ConversationSessionPage(
          sessions: next,
          hasMore: conversationSessionsHasMoreByAgent[agentId] ?? false,
        ),
        replaceAll: true,
        updateStatus: false,
      );
    } catch (_) {
      // Exact-session refresh is best effort. The catalog lane repairs misses.
      return false;
    } finally {
      conversationActiveRefreshTargets.remove(key);
      if (!exactSessionFound &&
          selectedConversationAgentId == agentId &&
          selectedConversationSessionId == sessionId) {
        unawaited(
          refreshConversationCatalogInternal(agentId, foreground: true),
        );
      }
    }
  }

  final _inFlightSessionPages = <String, Future<ConversationSessionPage>>{};
  final _inFlightSessionProgress =
      <String, List<ConversationSessionProgressCallback>>{};

  Future<ConversationSessionPage> readConversationSessionPage(
    String agentId, {
    String sessionId = '',
    required int offset,
    required int pageSize,
    String messageBefore = '',
    int? messageLimit,
    ConversationSessionProgressCallback? onProgress,
  }) {
    final bind = _historyBindFor(agentId);
    // The sidebar hands over the display id, while the native reader matches
    // the stable native session id. Resolving against the local catalog keeps
    // an exact-session read on the requested message page instead of falling
    // back to the browse preview.
    final resolvedSessionId =
        _resolveNativeSessionIdForRead(agentId, sessionId) ?? sessionId;
    final effectiveMessageLimit = resolvedSessionId.isEmpty
        ? messageLimit
        : messageLimit ?? _conversationMessagePageSize;
    // Concurrent readers of the exact same page share one native stream:
    // every additional caller would otherwise spawn its own licoup child
    // process holding the full session catalog in memory.
    final key =
        '$agentId|$resolvedSessionId|$offset|$pageSize|$messageBefore'
        '|${effectiveMessageLimit ?? ""}'
        '|${bind.runtimeConnection.isEmpty ? "" : bind.workingDirectory}';
    final inFlight = _inFlightSessionPages[key];
    if (inFlight != null) {
      if (onProgress != null) {
        (_inFlightSessionProgress[key] ??= []).add(onProgress);
      }
      return inFlight;
    }
    if (onProgress != null) {
      (_inFlightSessionProgress[key] ??= []).add(onProgress);
    }
    late final Future<ConversationSessionPage> future;
    future =
        _readConversationSessionPageExclusive(
          agentId,
          sessionId: sessionId,
          resolvedSessionId: resolvedSessionId,
          offset: offset,
          pageSize: pageSize,
          messageBefore: messageBefore,
          effectiveMessageLimit: effectiveMessageLimit,
          bind: bind,
          onProgress: (page) {
            for (final callback in List.of(
              _inFlightSessionProgress[key] ?? const [],
            )) {
              callback(page);
            }
          },
        ).whenComplete(() {
          if (identical(_inFlightSessionPages[key], future)) {
            _inFlightSessionPages.remove(key);
            _inFlightSessionProgress.remove(key);
          }
        });
    _inFlightSessionPages[key] = future;
    return future;
  }

  Future<ConversationSessionPage> _readConversationSessionPageExclusive(
    String agentId, {
    required String sessionId,
    required String resolvedSessionId,
    required int offset,
    required int pageSize,
    required String messageBefore,
    required int? effectiveMessageLimit,
    required AgentDispatchBind bind,
    ConversationSessionProgressCallback? onProgress,
  }) async {
    try {
      final streamedByIdentity = <String, AgentConversationSession>{};
      var hasMore = false;
      var nextMilestoneIndex = 0;
      await for (final session in conversationGateway.streamSessions(
        agentId: agentId,
        sessionId: resolvedSessionId,
        limit: pageSize + (resolvedSessionId.isEmpty ? 1 : 0),
        offset: offset,
        messageBefore: messageBefore,
        messageLimit: effectiveMessageLimit,
        bind: bind,
      )) {
        final identity = session.nativeSessionId.trim().isNotEmpty
            ? 'native:${session.nativeSessionId.trim()}'
            : 'projection:${session.id}';
        streamedByIdentity[identity] = session;
        final uniqueCount = streamedByIdentity.length;
        if (uniqueCount > pageSize) {
          hasMore = true;
          continue;
        }
        if (sessionId.isEmpty && onProgress != null) {
          while (nextMilestoneIndex <
                  conversationInitialProgressiveMilestones.length &&
              uniqueCount >=
                  conversationInitialProgressiveMilestones[nextMilestoneIndex]) {
            final milestone =
                conversationInitialProgressiveMilestones[nextMilestoneIndex];
            final progressive = sortConversationSessionsByUpdatedAt(
              streamedByIdentity.values.toList(growable: false),
            ).take(milestone).toList(growable: false);
            onProgress(
              ConversationSessionPage(sessions: progressive, hasMore: true),
            );
            nextMilestoneIndex += 1;
          }
        }
      }
      final streamed = sortConversationSessionsByUpdatedAt(
        streamedByIdentity.values.toList(growable: false),
      );
      final sessions = streamed.take(pageSize).toList(growable: false);
      _validateExactConversationPage(
        requestedSessionId: resolvedSessionId,
        sessions: sessions,
      );
      return ConversationSessionPage(sessions: sessions, hasMore: hasMore);
    } catch (_) {
      final loaded = sortConversationSessionsByUpdatedAt(
        await conversationGateway.loadSessions(
          agentId: agentId,
          sessionId: resolvedSessionId,
          limit: pageSize + (resolvedSessionId.isEmpty ? 1 : 0),
          offset: offset,
          messageBefore: messageBefore,
          messageLimit: effectiveMessageLimit,
          bind: bind,
        ),
      );
      final sessions = loaded.take(pageSize).toList(growable: false);
      _validateExactConversationPage(
        requestedSessionId: resolvedSessionId,
        sessions: sessions,
      );
      return ConversationSessionPage(
        sessions: sessions,
        hasMore: sessionId.isEmpty && loaded.length > pageSize,
      );
    }
  }

  AgentDispatchBind _historyBindFor(String agentId) {
    TargetCandidate? candidate;
    for (final target in scannedTargets) {
      if (target.target == agentId) {
        candidate = target;
        break;
      }
    }
    if (candidate?.hasValidVirtualMachineConnection != true) {
      return const AgentDispatchBind();
    }
    return AgentDispatchBind(
      workingDirectory: candidate!.remoteWorkingDirectory,
      runtimeConnection: candidate.runtimeConnection,
    );
  }

  Future<void> loadMoreConversationSessions(String agentId) async {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      return;
    }
    final normalized = agentId.trim();
    if (agentWorkspaceMobileRuntime) return;
    if (normalized.isEmpty ||
        isLoadingConversations ||
        conversationSessionLoadMoreTargets.contains(normalized) ||
        !(conversationSessionsHasMoreByAgent[normalized] ?? false)) {
      return;
    }
    conversationSessionLoadMoreTargets.add(normalized);
    agentWorkspaceSetLocalizedStatusMessage(
      '正在继续读取 $normalized 原生历史。',
      'Continuing to read native $normalized history.',
    );
    statusCaption = 'Agent chat';
    agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
    agentWorkspaceNotifyStateChanged();
    final sequence = beginConversationRequest();
    final completedLoadMoreCount =
        conversationSessionLoadMoreCountsByAgent[normalized] ?? 0;
    final pageSize = conversationSessionLoadMorePageSize(
      completedLoadMoreCount,
    );
    try {
      final offset = conversationSessionsByAgent[normalized]?.length ?? 0;
      final page = await readConversationSessionPage(
        normalized,
        offset: offset,
        pageSize: pageSize,
      );
      if (!_canApplyAgentBrowseRequest(normalized, sequence)) {
        return;
      }
      final previous = conversationSessionsByAgent[normalized] ?? const [];
      final next = mergeConversationSessionsByUpdatedAt(
        previous,
        page.sessions,
      );
      if (!conversationSessionListsEquivalent(previous, next)) {
        conversationSessionsByAgent = {
          ...conversationSessionsByAgent,
          normalized: next,
        };
      }
      conversationSessionsHasMoreByAgent = {
        ...conversationSessionsHasMoreByAgent,
        normalized: page.hasMore,
      };
      conversationSessionLoadMoreCountsByAgent = {
        ...conversationSessionLoadMoreCountsByAgent,
        normalized: completedLoadMoreCount + 1,
      };
      if (selectedConversationAgentId == normalized) {
        conversationReconcileSelectedSession(
          normalized,
          next,
          previous: previous,
        );
        agentWorkspaceSetLocalizedStatusMessage(
          page.hasMore
              ? '已读取 ${next.length} 条 $normalized 原生历史，滚动到底继续加载。'
              : '已读取 ${next.length} 条 $normalized 原生历史。',
          page.hasMore
              ? 'Read ${next.length} native $normalized sessions. Scroll to the bottom to load more.'
              : 'Read ${next.length} native $normalized sessions.',
        );
      }
    } finally {
      conversationSessionLoadMoreTargets.remove(normalized);
      agentWorkspaceNotifyConversationStructureChanged();
      agentWorkspaceNotifyStateChanged();
    }
  }

  /// Reconciles a completed live turn with the provider's durable history.
  ///
  /// Some runtimes acknowledge the turn before their history file is visible.
  /// The live turn remains the active, usable projection while these bounded
  /// retries run; a temporary filesystem lag must never turn a successful send
  /// into a failed or disabled conversation.
  Future<bool> reloadSelectedConversationSessionsAfterSend(
    String agentId, {
    String preferredNativeSessionId = '',
  }) async {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      await _loadSelectedConversationMessagePage(earlier: false);
      return selectedConversationSession != null;
    }
    final preferred = preferredNativeSessionId.trim();
    bool stillOwnsActiveSelection() {
      if (preferred.isEmpty) return true;
      if (selectedConversationAgentId != agentId ||
          newConversationDraftTokenFor(agentId).isNotEmpty) {
        return false;
      }
      final selectedId = selectedConversationSessionId.trim();
      if (selectedId.isEmpty) return false;
      if (selectedId == preferred) return true;
      for (final session
          in conversationSessionsByAgent[agentId] ?? const <Never>[]) {
        if (session.id != selectedId) continue;
        final nativeId = session.nativeSessionId.trim();
        return nativeId.isNotEmpty && nativeId == preferred;
      }
      return false;
    }

    const retryDelays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 200),
      Duration(milliseconds: 400),
      Duration(milliseconds: 800),
      Duration(milliseconds: 1600),
      Duration(milliseconds: 3200),
    ];
    for (final delay in retryDelays) {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      if (agentWorkspaceDisposed ||
          groupNativeSessions.conversationId.isNotEmpty ||
          !stillOwnsActiveSelection()) {
        return false;
      }
      try {
        final page = preferred.isEmpty
            ? await readConversationSessionPage(
                agentId,
                offset: 0,
                pageSize: conversationSessionPageSize,
              )
            : await readConversationSessionPage(
                agentId,
                sessionId: preferred,
                offset: 0,
                pageSize: 1,
              );
        final exactReadback = preferred.isEmpty
            ? page.sessions.isNotEmpty
            : page.sessions.any(
                (session) => session.nativeSessionId.trim() == preferred,
              );
        if (!exactReadback) continue;
        if (!stillOwnsActiveSelection()) return false;
        final committedPage = preferred.isEmpty
            ? page
            : ConversationSessionPage(
                sessions: mergeConversationSessionsByUpdatedAt(
                  conversationSessionsByAgent[agentId] ?? const <Never>[],
                  page.sessions,
                ),
                hasMore: conversationSessionsHasMoreByAgent[agentId] ?? false,
              );
        conversationCommitCatalog(
          agentId,
          committedPage,
          replaceAll: true,
          updateStatus: false,
        );
        return true;
      } catch (_) {
        // Durable history may still be committing. Retry without changing the
        // already successful send state or disabling the composer.
      }
    }
    return false;
  }

  void selectConversationSession(String sessionId) {
    final normalizedSessionId = sessionId.trim();
    if (groupNativeSessions.conversationId.isNotEmpty &&
        groupNativeSessions.resolve(
              selectedConversationAgentId,
              normalizedSessionId,
            ) ==
            null) {
      return;
    }
    final activeNativeSessionId = sendingConversationNativeSessionId.trim();
    final selectedAgentId =
        selectedConversationAgent?.target.trim() ??
        selectedConversationAgentId.trim();
    final selectsActiveNewConversation =
        preparingNewConversation &&
        isSendingConversationMessage &&
        selectedAgentId == sendingConversationAgentId.trim() &&
        selectedConversationSessions.any((session) {
          if (session.id.trim() != normalizedSessionId) return false;
          final nativeSessionId = session.nativeSessionId.trim();
          return (sendingConversationSessionId.trim().isNotEmpty &&
                  session.id.trim() == sendingConversationSessionId.trim()) ||
              (activeNativeSessionId.isNotEmpty &&
                  (nativeSessionId == activeNativeSessionId ||
                      session.id.trim() == activeNativeSessionId));
        });
    if (!selectsActiveNewConversation) {
      conversationClearNativeSessionPending(selectedConversationAgentId);
      abandonNewConversationDraft(selectedConversationAgentId);
    }
    clearConversationWorkingDirectoryOverride();
    selectedConversationSessionId = normalizedSessionId;
    agentWorkspaceNotifyConversationStructureChanged();
    agentWorkspaceNotifyStateChanged();
    conversationAttentionContextChanged();
    agentWorkspaceRecordCurrentAgentView();
    ensureConversationInterfaceModelCatalog();
    unawaited(_loadSelectedConversationMessagePage(earlier: false));
  }

  Future<void> loadEarlierConversationMessages() =>
      _loadSelectedConversationMessagePage(earlier: true);

  String get selectedConversationChildHistoryScope =>
      '$selectedConversationAgentId\u0000${selectedConversationSession?.nativeSessionId ?? ''}';

  Future<void> loadChildConversationMessages(
    String childSessionId, {
    bool earlier = false,
  }) async {
    final agentId = selectedConversationAgentId.trim();
    final parent = selectedConversationSession;
    if (agentWorkspaceDisposed || agentId.isEmpty || parent == null) return;
    final scope = selectedConversationChildHistoryScope;
    if (conversationChildHistoryScope != scope) {
      conversationChildHistoryScope = scope;
      conversationChildSessions = const {};
      conversationChildLoadingSessions.clear();
      conversationChildPageErrors = const {};
    }
    // Only a child explicitly supplied by native lineage is addressable here.
    final pending = <AgentConversationMessage>[
      ...parent.messages,
      ...selectedLiveConversationMessages,
      for (final child in conversationChildSessions.values) ...child.messages,
    ];
    AgentConversationMessage? recordedChild;
    while (pending.isNotEmpty) {
      final message = pending.removeLast();
      if (message.childSessionId == childSessionId) {
        recordedChild = message;
        break;
      }
      pending.addAll(message.childMessages);
    }
    if (recordedChild == null || childSessionId.isEmpty) return;
    final previous = conversationChildSessions[childSessionId];
    if (earlier && previous?.messagePage.hasEarlier != true) return;
    if (!earlier &&
        previous != null &&
        previous.sourceMessageCount >= recordedChild.childMessageCount &&
        previous.sourceRevision == recordedChild.childSourceRevision) {
      return;
    }
    if (!conversationChildLoadingSessions.add(childSessionId)) return;
    conversationChildPageErrors = {...conversationChildPageErrors}
      ..remove(childSessionId);
    agentWorkspaceNotifyActiveConversationChanged();
    agentWorkspaceNotifyStateChanged();
    try {
      final before = earlier ? previous!.messagePage.nextBefore : '';
      final AgentConversationSession incoming;
      final page = await readConversationSessionPage(
        agentId,
        sessionId: childSessionId,
        offset: 0,
        pageSize: 1,
        messageBefore: before,
        messageLimit: _conversationMessagePageSize,
      );
      incoming = page.sessions.single;
      if (agentWorkspaceDisposed ||
          selectedConversationChildHistoryScope != scope) {
        return;
      }
      final merged = previous == null
          ? incoming
          : earlier
          ? previous.mergeExactMessagePage(
              incoming,
              allowMessageRevisions: true,
            )
          : await _mergeLatestConversationMessagePage(
              agentId,
              previous,
              incoming,
            );
      if (agentWorkspaceDisposed ||
          selectedConversationChildHistoryScope != scope) {
        return;
      }
      conversationChildSessions = {
        ...conversationChildSessions,
        childSessionId: merged,
      };
    } on Object catch (error) {
      if (agentWorkspaceDisposed ||
          selectedConversationChildHistoryScope != scope) {
        return;
      }
      conversationChildPageErrors = {
        ...conversationChildPageErrors,
        childSessionId: _conversationMessagePageErrorCode(error),
      };
    } finally {
      if (!agentWorkspaceDisposed && conversationChildHistoryScope == scope) {
        conversationChildLoadingSessions.remove(childSessionId);
        agentWorkspaceNotifyActiveConversationChanged();
        agentWorkspaceNotifyStateChanged();
      }
    }
  }

  Future<AgentConversationSession> _mergeLatestConversationMessagePage(
    String agentId,
    AgentConversationSession previous,
    AgentConversationSession incoming,
  ) async {
    var latest = incoming;
    // A busy native turn can append more than one page between observations.
    // Fill only that gap, in ordinary 20-message pages, before joining it to
    // the reader's retained history.
    while (previous.messages.isNotEmpty &&
        previous.messagePage.endExclusive < latest.messagePage.start) {
      final before = latest.messagePage.nextBefore;
      final AgentConversationSession earlier;
      final page = await readConversationSessionPage(
        agentId,
        sessionId: latest.nativeSessionId,
        offset: 0,
        pageSize: 1,
        messageBefore: before,
        messageLimit: _conversationMessagePageSize,
      );
      earlier = page.sessions.single;
      if (earlier.messagePage.start >= latest.messagePage.start) {
        throw const FormatException('native_history_message_page_gap');
      }
      latest = latest.mergeExactMessagePage(
        earlier,
        allowMessageRevisions: true,
      );
    }
    return previous.mergeExactMessagePage(latest, allowMessageRevisions: true);
  }

  Future<void> _loadSelectedConversationMessagePage({
    required bool earlier,
  }) async {
    if (agentWorkspaceDisposed) return;
    final groupGeneration = groupNativeSessions.generation;
    final agentId = selectedConversationAgentId.trim();
    final selected = selectedConversationSession;
    final nativeSessionId = selected?.nativeSessionId.trim() ?? '';
    if (agentId.isEmpty || selected == null || nativeSessionId.isEmpty) return;
    if (earlier && !selected.messagePage.hasEarlier) return;
    final key = selectedConversationMessagePageKey;
    if (!conversationMessagePageLoadingKeys.add(key)) return;
    conversationMessagePageErrors = {
      for (final entry in conversationMessagePageErrors.entries)
        if (entry.key != key) entry.key: entry.value,
    };
    agentWorkspaceNotifyStateChanged();
    final messageBefore = earlier ? selected.messagePage.nextBefore : '';
    try {
      final AgentConversationSession incoming;
      final page = await readConversationSessionPage(
        agentId,
        sessionId: nativeSessionId,
        offset: 0,
        pageSize: 1,
        messageBefore: messageBefore,
        messageLimit: _conversationMessagePageSize,
      );
      incoming = page.sessions.single;
      if (agentWorkspaceDisposed ||
          groupGeneration != groupNativeSessions.generation ||
          selectedConversationAgentId.trim() != agentId ||
          selectedConversationSession?.nativeSessionId.trim() !=
              nativeSessionId) {
        return;
      }
      final current = selectedConversationSession!;
      final merged = earlier
          ? current.mergeExactMessagePage(incoming, allowMessageRevisions: true)
          : (current.messagePage.start < incoming.messagePage.start ||
                current.messages.length > incoming.messages.length)
          ? await _mergeLatestConversationMessagePage(
              agentId,
              current,
              incoming,
            )
          : incoming;
      if (agentWorkspaceDisposed ||
          groupGeneration != groupNativeSessions.generation ||
          selectedConversationAgentId.trim() != agentId ||
          selectedConversationSession?.nativeSessionId.trim() !=
              nativeSessionId) {
        return;
      }
      _replaceConversationSession(agentId, merged);
      lastError = '';
    } on Object catch (error) {
      if (agentWorkspaceDisposed ||
          groupGeneration != groupNativeSessions.generation) {
        return;
      }
      final code = _conversationMessagePageErrorCode(error);
      conversationMessagePageErrors = {
        ...conversationMessagePageErrors,
        key: code,
      };
      lastError = code;
      agentWorkspaceSetLocalizedStatusMessage(
        '原生历史消息页读取失败：$code',
        'Native history message page failed: $code',
      );
      statusCaption = 'Agent chat';
    } finally {
      conversationMessagePageLoadingKeys.remove(key);
      if (!agentWorkspaceDisposed) {
        agentWorkspaceNotifyConversationStructureChanged();
        agentWorkspaceNotifyStateChanged();
      }
    }
  }

  void _replaceConversationSession(
    String agentId,
    AgentConversationSession replacement,
  ) {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      if (groupNativeSessions.put(groupNativeSessions.generation, (
        agentId: agentId,
        nativeSessionId: replacement.nativeSessionId,
      ), replacement)) {
        selectedConversationSessionId = replacement.id;
      }
      return;
    }
    final previous = conversationSessionsByAgent[agentId] ?? const <Never>[];
    final next = <AgentConversationSession>[
      for (final session in previous)
        if (session.nativeSessionId.trim() ==
            replacement.nativeSessionId.trim())
          replacement
        else
          session,
    ];
    if (!next.any(
      (session) =>
          session.nativeSessionId.trim() == replacement.nativeSessionId.trim(),
    )) {
      next.add(replacement);
    }
    conversationSessionsByAgent = {
      ...conversationSessionsByAgent,
      agentId: List<AgentConversationSession>.unmodifiable(next),
    };
    selectedConversationSessionId = replacement.id;
  }

  String get selectedConversationWorkingDirectory {
    final agent = selectedConversationAgent;
    if (agent == null) return '';
    if (agent.hasValidVirtualMachineConnection) {
      return agent.remoteWorkingDirectory.trim();
    }
    final agentSessions = conversationSessionCatalogFor(agent.target);
    // Explicit user bind for the next turn wins over session provenance and
    // the shared client-owned fallback.
    final draftDirectory =
        (newConversationWorkingDirectories[agent.target] ?? '').trim();
    if (isBoundableConversationWorkingDirectory(
      draftDirectory,
      dataHome: agentWorkspaceDataRoot,
    )) {
      return draftDirectory;
    }
    if (!preparingNewConversation) {
      final sessionDirectory =
          selectedConversationSession?.workingDirectory.trim() ?? '';
      if (isUsableLocalConversationWorkingDirectory(
        sessionDirectory,
        dataHome: agentWorkspaceDataRoot,
      )) {
        return sessionDirectory;
      }
      // Same native identity may appear twice (turn projection + catalog).
      // Prefer the catalog copy's project directory before agent-wide history.
      final selectedNativeId =
          selectedConversationSession?.nativeSessionId.trim() ?? '';
      if (selectedNativeId.isNotEmpty) {
        for (final session in agentSessions) {
          if (session.nativeSessionId.trim() != selectedNativeId) {
            continue;
          }
          final directory = session.workingDirectory.trim();
          if (isUsableLocalConversationWorkingDirectory(
            directory,
            dataHome: agentWorkspaceDataRoot,
          )) {
            return directory;
          }
        }
      }
    }
    final historicalDirectory = historicalConversationWorkingDirectory(
      agentSessions,
      dataHome: agentWorkspaceDataRoot,
    );
    if (historicalDirectory.isNotEmpty) {
      return historicalDirectory;
    }
    final remoteDirectory = agent.remoteWorkingDirectory.trim();
    if (isUsableLocalConversationWorkingDirectory(
      remoteDirectory,
      dataHome: agentWorkspaceDataRoot,
    )) {
      return remoteDirectory;
    }
    return localConversationWorkingDirectoryFallback(
      agentId: agent.target,
      dataHome: agentWorkspaceDataRoot,
    );
  }

  /// Local desktop agents may always rebind the next-turn working directory.
  /// The composer defaults to the shared client-owned `agent-workspace` and
  /// must stay clickable — never locked — so the user can pick a project.
  /// Sending a turn does not lock the capsule; the bind applies to later turns.
  bool get canSelectNewConversationWorkingDirectory {
    final agent = selectedConversationAgent;
    return agent != null &&
        !agentWorkspaceMobileRuntime &&
        !agent.hasValidVirtualMachineConnection;
  }

  void selectNewConversationWorkingDirectory(String path) {
    final agent = selectedConversationAgent;
    if (agent == null || !canSelectNewConversationWorkingDirectory) {
      return;
    }
    final normalized = path.trim();
    if (isUnboundedLocalAgentWorkspace(normalized)) {
      lastError = 'conversation_working_directory_unbounded';
      agentWorkspaceSetLocalizedStatusMessage(
        '所选目录是个人目录树的根，代理会索引其中全部文件，请改选具体项目目录。',
        'The selected directory is the root of a personal tree that the agent '
            'would index in full. Choose a specific project directory instead.',
      );
      statusCaption = 'Agent chat';
      agentWorkspaceNotifyActiveConversationChanged();
      agentWorkspaceNotifyStateChanged();
      return;
    }
    if (!_validLocalConversationWorkingDirectory(normalized)) {
      lastError = 'conversation_working_directory_invalid';
      agentWorkspaceSetLocalizedStatusMessage(
        '所选工作目录无效，已保留当前选择。',
        'The selected working directory is invalid. The current selection was kept.',
      );
      statusCaption = 'Agent chat';
      agentWorkspaceNotifyActiveConversationChanged();
      agentWorkspaceNotifyStateChanged();
      return;
    }
    newConversationWorkingDirectories = {
      ...newConversationWorkingDirectories,
      agent.target: normalized,
    };
    lastError = '';
    agentWorkspaceSetLocalizedStatusMessage(
      '已更新工作目录。',
      'Updated the working directory.',
    );
    statusCaption = 'Agent chat';
    agentWorkspaceNotifyActiveConversationChanged();
    agentWorkspaceNotifyStateChanged();
  }

  /// Drops a pending next-turn working-directory bind for the selected agent.
  void clearConversationWorkingDirectoryOverride() {
    final agent = selectedConversationAgent;
    final key = agent?.target.trim() ?? '';
    if (key.isEmpty || !newConversationWorkingDirectories.containsKey(key)) {
      return;
    }
    newConversationWorkingDirectories = {
      for (final entry in newConversationWorkingDirectories.entries)
        if (entry.key != key) entry.key: entry.value,
    };
  }

  /// Primes the new-conversation draft for the selected agent: the first sent
  /// message creates its session in a historical working directory.
  ///
  /// Prefer the currently selected session's cwd, then the newest usable cwd
  /// across that agent's loaded history. Desktop selects an agent before its
  /// session list finishes loading, so [conversationCommitCatalog] re-invokes
  /// this once history arrives when the draft is still empty.
  void conversationPrimeNewConversationDraft() {
    final agent = selectedConversationAgent;
    if (agent == null) {
      return;
    }
    final existingDraft =
        (newConversationWorkingDirectories[agent.target] ?? '').trim();
    if (isBoundableConversationWorkingDirectory(
      existingDraft,
      dataHome: agentWorkspaceDataRoot,
    )) {
      return;
    }
    final selectedDirectory =
        selectedConversationSession?.workingDirectory.trim() ?? '';
    final previousWorkingDirectory =
        isUsableLocalConversationWorkingDirectory(
          selectedDirectory,
          dataHome: agentWorkspaceDataRoot,
        )
        ? selectedDirectory
        : historicalConversationWorkingDirectory(
            conversationSessionsByAgent[agent.target] ?? const [],
            dataHome: agentWorkspaceDataRoot,
          );
    if (previousWorkingDirectory.isEmpty) {
      return;
    }
    newConversationWorkingDirectories = {
      ...newConversationWorkingDirectories,
      agent.target: previousWorkingDirectory,
    };
  }

  @override
  bool conversationCommitCatalog(
    String agentId,
    ConversationSessionPage page, {
    required bool replaceAll,
    required bool updateStatus,
    bool notifyChanges = true,
    bool clearLiveProjectionFromProviderReadback = true,
  }) {
    final changed = super.conversationCommitCatalog(
      agentId,
      page,
      replaceAll: replaceAll,
      updateStatus: updateStatus,
      notifyChanges: notifyChanges,
      clearLiveProjectionFromProviderReadback:
          clearLiveProjectionFromProviderReadback,
    );
    if (selectedConversationAgentId == agentId && preparingNewConversation) {
      conversationPrimeNewConversationDraft();
    }
    return changed;
  }

  void startNewConversationSession() {
    final agent = selectedConversationAgent;
    if (agent == null) {
      return;
    }
    conversationClearNativeSessionPending(agent.target);
    conversationPrimeNewConversationDraft();
    selectedConversationSessionId = '';
    beginNewConversationDraft(agent.target);
    lastError = '';
    agentWorkspaceSetLocalizedStatusMessage(
      '已准备 ${agent.label} 新对话，发送首条消息后创建。',
      'A new ${agent.label} conversation is ready and will be created after you send the first message.',
    );
    statusCaption = 'Agent chat';
    agentWorkspaceNotifyConversationStructureChanged();
    agentWorkspaceNotifyStateChanged();
    conversationAttentionContextChanged(immediateActive: false);
    agentWorkspaceRecordCurrentAgentView();
    ensureConversationInterfaceModelCatalog(agent.target);
  }

  Future<void> deleteConversationSession(String sessionId) async {
    final agentId = selectedConversationAgentId;
    if (agentId.isEmpty || sessionId.isEmpty) {
      return;
    }
    lastError = nativeConversationReadOnlyMessageZh;
    agentWorkspaceSetLocalizedStatusMessage(
      '原生历史只读，未删除源会话。',
      'Native history is read-only; the source session was not deleted.',
    );
    statusCaption = 'Agent chat';
    agentWorkspaceNotifyStateChanged();
  }

  Future<bool> _bindConversationRuntimeForSelection(String agentId) async {
    final ownsLoading = conversationSessionLoadingTargets.add(agentId);
    if (ownsLoading) {
      agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
      agentWorkspaceNotifyStateChanged();
    }
    try {
      return await agentWorkspaceEnsureConversationRuntimeBinding(agentId);
    } finally {
      if (ownsLoading) {
        conversationSessionLoadingTargets.remove(agentId);
        if (!agentWorkspaceDisposed && selectedConversationAgentId == agentId) {
          agentWorkspaceNotifyConversationStructureChanged(
            activeChanged: false,
          );
          agentWorkspaceNotifyStateChanged();
        }
      }
    }
  }

  Future<void> selectConversationAgent(String agentId) async {
    final normalizedAgentId = agentId.trim();
    if (normalizedAgentId.isEmpty) {
      return;
    }
    if (groupNativeSessions.conversationId.isNotEmpty) {
      selectedConversationAgentId = normalizedAgentId;
      selectedConversationSessionId = '';
      agentWorkspaceNotifyConversationStructureChanged();
      agentWorkspaceNotifyStateChanged();
      return;
    }
    if (normalizedAgentId == selectedConversationAgentId &&
        selectedConversationSessions.isNotEmpty) {
      var runtimeBound = true;
      if (!agentWorkspaceMobileRuntime) {
        runtimeBound = await _bindConversationRuntimeForSelection(
          normalizedAgentId,
        );
        if (agentWorkspaceDisposed ||
            selectedConversationAgentId != normalizedAgentId) {
          return;
        }
      }
      // A catalog without a project cwd is still a valid cached catalog.
      // Refresh a recorded project that moved or disappeared, after binding
      // the executable; a failed rebind must preserve the cached list.
      final cachedSessions =
          conversationSessionsByAgent[normalizedAgentId] ?? const [];
      final hasUsableWorkingDirectory = cachedSessions.any(
        (session) => isUsableLocalConversationWorkingDirectory(
          session.workingDirectory,
          dataHome: agentWorkspaceDataRoot,
        ),
      );
      if (runtimeBound &&
          !hasUsableWorkingDirectory &&
          cachedSessions.any(
            (session) => isBoundableConversationWorkingDirectory(
              session.workingDirectory,
              dataHome: agentWorkspaceDataRoot,
            ),
          )) {
        await loadConversationSessions(normalizedAgentId);
        if (agentWorkspaceDisposed ||
            selectedConversationAgentId != normalizedAgentId) {
          return;
        }
        conversationPrimeNewConversationDraft();
      }
      acknowledgeConversationTabWorkFinished(normalizedAgentId);
      conversationAttentionContextChanged();
      agentWorkspaceNotifyStateChanged();
      agentWorkspaceRecordCurrentAgentView();
      return;
    }

    acknowledgeConversationTabWorkFinished(normalizedAgentId);
    selectedConversationAgentId = normalizedAgentId;
    agentWorkspaceSetLocalizedStatusMessage(
      '正在读取 $normalizedAgentId 原生历史。',
      'Reading native $normalizedAgentId history.',
    );
    statusCaption = 'Agent chat';
    if (agentWorkspaceMobileRuntime) {
      abandonNewConversationDraft(normalizedAgentId);
      agentWorkspaceNotifyConversationStructureChanged();
      agentWorkspaceNotifyStateChanged();
      stopConversationRefreshScheduling();
      await loadConversationSessions(normalizedAgentId);
      agentWorkspaceRecordCurrentAgentView();
      return;
    }
    // Desktop lands on the new-conversation home instead of auto-opening the
    // most recent session; the recent list loads in the background.
    conversationPrimeNewConversationDraft();
    selectedConversationSessionId = '';
    beginNewConversationDraft(normalizedAgentId);
    agentWorkspaceRecordCurrentAgentView();
    agentWorkspaceNotifyConversationStructureChanged();
    agentWorkspaceNotifyStateChanged();
    await _bindConversationRuntimeForSelection(normalizedAgentId);
    if (agentWorkspaceDisposed ||
        selectedConversationAgentId != normalizedAgentId) {
      return;
    }
    if (conversationSessionsByAgent.containsKey(normalizedAgentId)) {
      conversationAttentionContextChanged();
      agentWorkspaceRecordCurrentAgentView();
      return;
    }
    await loadConversationSessions(normalizedAgentId);
    agentWorkspaceRecordCurrentAgentView();
  }

  Future<void> loadConversationSessions(String agentId) async {
    if (groupNativeSessions.conversationId.isNotEmpty) {
      return;
    }
    final normalizedAgentId = agentId.trim();
    if (normalizedAgentId.isEmpty ||
        conversationSessionLoadingTargets.contains(normalizedAgentId)) {
      return;
    }
    if (agentWorkspaceMobileRuntime) {
      // The mobile runtime has no native history transport until the mobile
      // clients adopt LicoArc pairing.
      stopConversationRefreshScheduling();
      return;
    }

    conversationSessionLoadingTargets.add(normalizedAgentId);
    if (selectedConversationAgentId == normalizedAgentId) {
      lastError = '';
      agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
      agentWorkspaceNotifyStateChanged();
    }
    final sequence = beginConversationRequest();
    try {
      final page = await readConversationSessionPage(
        normalizedAgentId,
        offset: 0,
        pageSize: conversationSessionPageSize,
        onProgress: (progress) {
          if (!_canApplyAgentBrowseRequest(normalizedAgentId, sequence)) {
            return;
          }
          conversationCommitCatalog(
            normalizedAgentId,
            progress,
            replaceAll: true,
            updateStatus: false,
          );
        },
      );
      if (!_canApplyAgentBrowseRequest(normalizedAgentId, sequence)) {
        return;
      }
      conversationCommitCatalog(
        normalizedAgentId,
        page,
        replaceAll: true,
        updateStatus: selectedConversationAgentId == normalizedAgentId,
        notifyChanges: false,
      );
      conversationSessionLoadMoreCountsByAgent = {
        ...conversationSessionLoadMoreCountsByAgent,
        normalizedAgentId: 0,
      };
    } catch (_) {
      if (selectedConversationAgentId == normalizedAgentId) {
        lastError = 'native_history_load_failed';
        agentWorkspaceSetLocalizedStatusMessage(
          '$normalizedAgentId 原生历史读取失败。',
          'Failed to read native $normalizedAgentId history.',
        );
        statusCaption = 'Agent chat';
        if (conversationPendingNativeSessionId(normalizedAgentId).isNotEmpty) {
          selectedConversationSessionId =
              conversationSessionReadbackPendingSelectionId;
        } else if (selectedConversationSessions.isEmpty) {
          selectedConversationSessionId =
              conversationSessionLoadFailedSelectionId;
        }
      }
    } finally {
      conversationSessionLoadingTargets.remove(normalizedAgentId);
      if (selectedConversationAgentId == normalizedAgentId) {
        _confirmCurrentViewRestore(normalizedAgentId);
        agentWorkspaceNotifyConversationStructureChanged();
        agentWorkspaceNotifyStateChanged();
        conversationAttentionContextChanged(immediateActive: false);
      }
    }
  }

  /// Confirms the globally restored session against the loaded history once
  /// the session list arrives: reopen the restored session when it still
  /// exists, otherwise keep the newest session the reconciliation already
  /// selected.
  void _confirmCurrentViewRestore(String agentId) {
    final restoreSessionId = currentViewRestoreSessionId.trim();
    if (restoreSessionId.isEmpty) {
      return;
    }
    currentViewRestoreSessionId = '';
    final sessions = conversationSessionsByAgent[agentId] ?? const <Never>[];
    AgentConversationSession? restored;
    for (final session in sessions) {
      if (session.id == restoreSessionId ||
          session.nativeSessionId.trim() == restoreSessionId) {
        restored = session;
        break;
      }
    }
    if (restored != null) {
      setSelectedConversationSessionId(agentId, restored.id);
    }
  }

  /// Applies an Agent selection from the global current-view snapshot.
  bool restoreCurrentAgentView(String agentId, String sessionId) {
    final normalizedAgentId = agentId.trim();
    if (normalizedAgentId.isEmpty) return false;
    final visibleTargets = scannedTargets
        .where((target) => target.isConversationAgent)
        .toList(growable: false);
    if (!visibleTargets.any((target) => target.target == normalizedAgentId)) {
      return false;
    }
    selectedConversationAgentId = normalizedAgentId;
    final normalizedSessionId = sessionId.trim();
    if (normalizedSessionId.isNotEmpty) {
      final loaded = conversationSessionsByAgent[normalizedAgentId] ?? const [];
      if (loaded.any((session) => session.id == normalizedSessionId)) {
        setSelectedConversationSessionId(
          normalizedAgentId,
          normalizedSessionId,
        );
      } else {
        currentViewRestoreSessionId = normalizedSessionId;
        unawaited(loadConversationSessions(normalizedAgentId));
      }
    }
    lastError = '';
    agentWorkspaceNotifyConversationStructureChanged();
    agentWorkspaceNotifyStateChanged();
    ensureConversationInterfaceModelCatalog(normalizedAgentId);
    return true;
  }

  Future<void> refreshConversationSessions(String agentId) async {
    await refreshConversationCatalogInternal(agentId.trim(), foreground: true);
    conversationAttentionContextChanged(immediateActive: false);
  }

  /// Loads the Agent's 1:1 browse catalog even while a Canonical group is
  /// selected. Group-bound sessions stay in [groupNativeSessions]; this write
  /// only fills [conversationSessionsByAgent]. Already-loaded catalogs are
  /// left in place so returning to the contact list does not re-scan.
  Future<void> ensureAgentBrowseCatalog(String agentId) async {
    final normalized = agentId.trim();
    if (normalized.isEmpty ||
        agentWorkspaceMobileRuntime ||
        agentWorkspaceDisposed ||
        conversationSessionsByAgent.containsKey(normalized) ||
        !conversationCatalogWarmCompleted.add(normalized) ||
        !conversationBackgroundRefreshTargets.add(normalized)) {
      return;
    }
    // The contact row shows its loading skeleton while this first page is in
    // flight — silent warm still skips error/status writes, but the pending
    // state itself is visible by design. The structure signal carries the
    // loading target into the native catalog projection; state notify covers
    // direct controller listeners.
    agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
    agentWorkspaceNotifyStateChanged();
    try {
      final page = await readConversationSessionPage(
        normalized,
        offset: 0,
        pageSize: conversationRecentCatalogPageSize,
      );
      if (agentWorkspaceDisposed) {
        return;
      }
      final existing = conversationSessionsByAgent[normalized];
      if (existing != null && existing.length >= page.sessions.length) {
        if (!conversationSessionsHasMoreByAgent.containsKey(normalized)) {
          conversationSessionsHasMoreByAgent = {
            ...conversationSessionsHasMoreByAgent,
            normalized: page.hasMore,
          };
        }
        return;
      }
      conversationCommitCatalog(
        normalized,
        page,
        replaceAll: true,
        updateStatus: false,
      );
    } catch (_) {
      // Contact-list warm is silent. Opening the Agent can retry a failed
      // first page through the ordinary selected-history path.
    } finally {
      conversationBackgroundRefreshTargets.remove(normalized);
      // A failed warm leaves no catalog commit to repaint the row — clear the
      // skeleton explicitly so the row falls back to its honest empty state.
      agentWorkspaceNotifyConversationStructureChanged(activeChanged: false);
      agentWorkspaceNotifyStateChanged();
    }
  }

  Future<void> ensureConversationAgentBrowseCatalogs() {
    final pending = <Future<void>>[];
    final seen = <String>{};
    for (final target in scannedTargets) {
      if (!target.isConversationAgent) {
        continue;
      }
      final agentId = target.target.trim();
      if (agentId.isEmpty || !seen.add(agentId)) {
        continue;
      }
      pending.add(ensureAgentBrowseCatalog(agentId));
    }
    if (pending.isEmpty) {
      return Future<void>.value();
    }
    return Future.wait(pending);
  }

  /// Maps a display session id to the stable native session id the native
  /// reader matches, when the local catalog knows the mapping. Returns null
  /// when [sessionId] is empty or the session has no native identity, so the
  /// caller keeps using the display id (catalog browse path).
  String? _resolveNativeSessionIdForRead(String agentId, String sessionId) {
    if (sessionId.isEmpty) {
      return null;
    }
    final sessions = conversationSessionCatalogFor(agentId);
    for (final session in sessions) {
      if (session.id == sessionId) {
        final nativeId = session.nativeSessionId.trim();
        return nativeId.isNotEmpty ? nativeId : null;
      }
    }
    return null;
  }

  void _validateExactConversationPage({
    required String requestedSessionId,
    required List<AgentConversationSession> sessions,
  }) {
    final requested = requestedSessionId.trim();
    if (requested.isEmpty) return;
    if (sessions.isEmpty) {
      throw const FormatException('native_history_session_not_found');
    }
    if (sessions.length != 1) {
      throw const FormatException('native_history_session_ambiguous');
    }
    final returned = sessions.single.nativeSessionId.trim();
    if (returned.isEmpty) {
      throw const FormatException('native_history_session_identity_missing');
    }
    if (returned != requested) {
      throw const FormatException('native_history_session_identity_mismatch');
    }
  }

  /// Conversation-interface entry: load this Agent's native model catalog.
  /// Unused-agent discovery still omits CLI and other-app named stores.
  void ensureConversationInterfaceModelCatalog([String? agentId]) =>
      ensureConversationInterfaceModelCatalogEntry(agentId: agentId);

  /// Conversation-interface entry with the explicit force-entry option.
  /// [forceEntry] bypasses settled freshness after an explicit interface
  /// entry while an in-flight lookup is joined.
  void ensureConversationInterfaceModelCatalogEntry({
    String? agentId,
    bool forceEntry = false,
  }) {
    final id = (agentId ?? selectedConversationAgentId).trim();
    if (id.isEmpty) {
      return;
    }
    agentWorkspaceEnsureSelectedAgentModelCatalog(id, forceEntry: forceEntry);
  }
}

String _conversationMessagePageErrorCode(Object error) {
  final raw = error is FormatException ? error.message : error.toString();
  const known = <String>{
    'native_history_session_not_found',
    'native_history_session_ambiguous',
    'native_history_session_identity_missing',
    'native_history_session_identity_mismatch',
    'native_history_message_page_invalid',
    'native_history_message_page_gap',
    'native_history_message_page_overlap',
    'native_history_message_identity_duplicate',
    'native_history_message_total_mismatch',
  };
  for (final code in known) {
    if (raw.contains(code)) return code;
  }
  return 'native_history_message_page_failed';
}

bool _validLocalConversationWorkingDirectory(String value) {
  return value.isNotEmpty &&
      value.length <= 4096 &&
      p.isAbsolute(value) &&
      !value.contains(RegExp(r'[\u0000-\u001f\u007f]'));
}
