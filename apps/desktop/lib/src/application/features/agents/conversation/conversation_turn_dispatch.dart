part of 'conversation_message_controller.dart';

extension _ConversationTurnDispatch on AgentConversationMessageController {
  Future<void> _sendConversationTurn(ConversationQueuedTurn initialTurn) async {
    var queuedTurn = initialTurn;
    final conversationOwnerAgentId =
        queuedTurn.conversationOwnerAgentId.trim().isEmpty
        ? queuedTurn.agent.target
        : queuedTurn.conversationOwnerAgentId.trim();
    final messageText = queuedTurn.text;
    final selectedSession = queuedTurn.session;
    var completedSuccessfully = false;
    isSendingConversationMessage = true;
    conversationTurnCancellationRequested = false;
    sendingConversationAgentId = queuedTurn.agent.target;
    sendingConversationSessionId = selectedSession?.id.trim() ?? '';
    sendingConversationNativeSessionId = queuedTurn.nativeSessionId;
    sendingConversationTurnId = '';
    _clearPersistentTurn();
    var firstTerminalFailureCode = '';

    statusCaption = 'Agent chat';
    agentWorkspaceNotifyActiveConversationChanged();
    agentWorkspaceNotifyStateChanged();
    conversationAttentionContextChanged();
    try {
      while (true) {
        final agent = queuedTurn.agent;
        sendingConversationAgentId = agent.target;
        sendingConversationSessionId = selectedSession?.id.trim() ?? '';
        sendingConversationNativeSessionId = queuedTurn.nativeSessionId;
        sendingConversationTurnId = '';
        _clearPersistentTurn();
        lastError = '';
        setConversationTabActivity(
          agent.target,
          AgentConversationTabActivity.none,
        );
        agentWorkspaceSetLocalizedStatusMessage(
          'Sending the message through the ${agent.label} runtime adapter.',
          'Sending the message through the ${agent.label} runtime adapter.',
        );
        statusCaption = 'Agent chat';
        agentWorkspaceNotifyStateChanged();
        final sessionId = queuedTurn.nativeSessionId;
        final workingDirectory = queuedTurn.workingDirectory;
        late final Map<String, dynamic> result;
        var streamedText = '';
        final streamedTextByParticipant = <String, String>{};
        AgentDispatchTurnResult? turn;
        await for (final event in conversationGateway.sendStreaming(
          agentId: agent.target,
          text: messageText,
          sessionId: sessionId,
          bind: AgentDispatchBind(
            sessionPath: selectedSession?.sourcePath ?? '',
            workingDirectory: workingDirectory,
            binaryPath: agent.binaryPath ?? '',
            model: queuedTurn.model,
            reasoningEffort: queuedTurn.reasoningEffort,
            licoProfile: queuedTurn.licoProfile,
            acceptanceMode: '',
            // The composer's explicit selection is the user's own decision;
            // empty keeps the agent's interactive default so native requests
            // are never auto-allowed without that choice.
            permissionMode: queuedTurn.permissionMode,
            allowedTools: queuedTurn.allowedTools,
            runtimeConnection: agent.runtimeConnection,
          ),
          attachments: queuedTurn.attachments,
        )) {
          // Closing the UI only detaches its projection. The native host
          // still owns this turn and must keep draining it to completion.
          // Returning here would cancel the Dart subscription and close the
          // transport that carries the already accepted Agent work.
          if (agentWorkspaceDisposed) continue;
          _capturePersistentTurn(event);
          final eventSessionId = event.sessionId.trim();
          final eventTurnId = event.turnId.trim();
          if (eventSessionId.isNotEmpty) {
            sendingConversationNativeSessionId = eventSessionId;
          }
          if (eventTurnId.isNotEmpty) {
            sendingConversationTurnId = eventTurnId;
          }
          conversationApplyDelta(
            scopeKey: queuedTurn.scopeKey,
            event: event,
            participantAgentId: agent.target,
            participantLabel: queuedTurn.participantLabel,
            participantRole: queuedTurn.participantRole,
          );
          final terminalTransition = event.payload['terminalTransition'];
          if (terminalTransition is Map) {
            final terminalKind = (terminalTransition['kind'] ?? '').toString();
            if (terminalKind == 'failed') {
              final code = (terminalTransition['code'] ?? '').toString().trim();
              if (firstTerminalFailureCode.isEmpty && code.isNotEmpty) {
                firstTerminalFailureCode = code;
              }
            }
          }
          if (event.kind == 'dispatch.turn.bound' ||
              event.kind == 'agent.turn.accepted' ||
              event.kind == 'agent.turn.processing') {
            continue;
          }
          if (event.kind == 'agent.message.chunk' ||
              event.kind == 'agent.message.completed') {
            final chunk = (event.payload['text'] ?? '').toString();
            if (chunk.isNotEmpty) {
              final participantAgentId =
                  (event.payload['participantAgentId'] ?? agent.target)
                      .toString()
                      .trim();
              final participantRole =
                  (event.payload['participantRole'] ??
                          queuedTurn.participantRole)
                      .toString()
                      .trim();
              final participantKey =
                  '$participantAgentId\u0000$participantRole\u0000${(event.payload['messageUnit'] ?? '').toString().trim()}';
              final participantText =
                  ConversationRuntimeResultPolicy.mergeProgressiveText(
                    streamedTextByParticipant[participantKey] ?? '',
                    chunk,
                    completed: event.kind == 'agent.message.completed',
                  );
              streamedTextByParticipant[participantKey] = participantText;
              if (participantAgentId == agent.target) {
                streamedText = participantText;
              }
            }
          } else if (event.kind == 'permission.denied') {
            final toolName = (event.payload['toolName'] ?? '')
                .toString()
                .trim();
            if (toolName.isNotEmpty) {
              pendingPermissionRetryAgentId = agent.target;
              pendingPermissionRetryTool = toolName;
              pendingPermissionRetryText = queuedTurn.text;
              pendingPermissionRetryAttachments = queuedTurn.attachments;
            }
          } else if (event.kind == 'agent.approval.needed') {
            await conversationHandleNativeApprovalNeeded(
              agentId: agent.target,
              event: event,
            );
          } else if (event.kind == 'dispatch.turn.completed' ||
              event.kind == 'dispatch.turn.failed') {
            final raw = Map<String, dynamic>.from(event.payload);
            final ok = raw['ok'] == true;
            // Defer lifecycle `failed` until quota fallback is ruled out so a
            // later Daily Conversation capsule can still advance the turn.
            final nested = raw['error'];
            final rawCode = nested is Map
                ? (nested['code'] ?? '')
                : (raw['code'] ?? '');
            if (!ok && firstTerminalFailureCode.isEmpty) {
              firstTerminalFailureCode = rawCode.toString().trim();
            }
            turn = AgentDispatchTurnResult(
              ok: ok,
              sessionId: event.sessionId,
              turnId: event.turnId,
              status: (raw['turnStatus'] ?? raw['status'] ?? '').toString(),
              failureCode: ok ? '' : rawCode.toString(),
              errorMessage: ok
                  ? ''
                  : (nested is Map ? (nested['message'] ?? '') : '').toString(),
              raw: raw,
            );
            if (ok && streamedText.trim().isEmpty) {
              final terminalText = (raw['text'] ?? '').toString().trim();
              if (terminalText.isNotEmpty) {
                streamedText = terminalText;
              }
            }
          }
        }
        result =
            (turn ??
                    AgentDispatchTurnResult(
                      ok: false,
                      sessionId: sessionId,
                      failureCode: 'dispatch_stream_incomplete',
                      raw: const <String, dynamic>{
                        'ok': false,
                        'code': 'dispatch_stream_incomplete',
                      },
                    ))
                .raw;
        if (agentWorkspaceDisposed) {
          // The turn has reached a terminal native result. The disposed UI no
          // longer projects it, but returning here must not reclassify the
          // completed Agent work as a transport failure.
          completedSuccessfully = result['ok'] == true;
          break;
        }
        final returnedSessionId =
            (result['nativeSessionId'] ??
                    result['threadId'] ??
                    result['sessionId'] ??
                    '')
                .toString()
                .trim();
        if (returnedSessionId.isNotEmpty) {
          sendingConversationNativeSessionId = returnedSessionId;
          conversationTurnQueue.bindAwaitingSession(
            agentId: agent.target,
            nativeSessionId: returnedSessionId,
          );
        }
        if (result['ok'] == true) {
          if (returnedSessionId.isEmpty) {
            if (sessionId.isNotEmpty) {
              conversationMarkNativeSessionPending(agent.target, sessionId);
            }
            lastError = 'native_session_id_missing_from_result';
            recordConversationTabSendOutcome(
              agentId: agent.target,
              ok: false,
              failureCode: lastError,
            );
            agentWorkspaceSetLocalizedStatusMessage(
              '${agent.label} did not return a native session ID. The result was rejected.',
              '${agent.label} did not return a native session ID. The result was rejected.',
            );
            statusCaption = 'Agent chat';
            break;
          }
          if (sessionId.isNotEmpty && returnedSessionId != sessionId) {
            setSelectedConversationSessionId(
              agent.target,
              conversationSessionLoadFailedSelectionId,
            );
            lastError = 'native_session_id_mismatch';
            recordConversationTabSendOutcome(
              agentId: agent.target,
              ok: false,
              failureCode: lastError,
            );
            agentWorkspaceSetLocalizedStatusMessage(
              '${agent.label} returned a different native session. The result was rejected.',
              '${agent.label} returned a different native session. The result was rejected.',
            );
            statusCaption = 'Agent chat';
            break;
          }
          if (!ConversationRuntimeResultPolicy.effectiveSettingsMatch(
            result,
            requestedModel: queuedTurn.model,
            requestedReasoningEffort: queuedTurn.reasoningEffort,
          )) {
            conversationMarkNativeSessionPending(
              agent.target,
              returnedSessionId,
            );
            lastError = 'native_effective_settings_mismatch';
            recordConversationTabSendOutcome(
              agentId: agent.target,
              ok: false,
              failureCode: lastError,
            );
            agentWorkspaceSetLocalizedStatusMessage(
              '${agent.label} did not confirm the requested native model settings. The result was rejected.',
              '${agent.label} did not confirm the requested native model settings. The result was rejected.',
            );
            statusCaption = 'Agent chat';
            break;
          }
        }
        if (result['ok'] != true) {
          final clientError = ConversationRuntimeResultPolicy.clientError(
            result,
          );
          lastError = ConversationRuntimeResultPolicy.surfacedFailureCode(
            result,
          );
          recordConversationTabSendOutcome(
            agentId: agent.target,
            ok: false,
            result: result,
            failureCode: lastError,
          );
          if (ConversationRuntimeResultPolicy.outcomeMayBeUnknown(
            clientError,
          )) {
            if (sessionId.isNotEmpty) {
              conversationMarkNativeSessionPending(agent.target, sessionId);
            }
          }
          final localized = ClientApplicationStrings.forPreference(
            'system',
          ).conversationClientError(clientError);
          agentWorkspaceSetLocalizedStatusMessage(localized, localized);
          statusCaption = 'Agent chat';
          break;
        }
        recordConversationTabSendOutcome(agentId: agent.target, ok: true);
        agentWorkspaceSetLocalizedStatusMessage(
          'Sent the message through the ${agent.label} runtime adapter.',
          'Sent the message through the ${agent.label} runtime adapter.',
        );

        // The streamed turn is authoritative for immediate interaction. Keep
        // it selected and usable, then reconcile provider history in the
        // background once the runtime has finished persisting its transcript.
        final projectionSaved = await conversationCommitTurnBoundNativeReadback(
          agentId: conversationOwnerAgentId,
          nativeSessionId: returnedSessionId,
          messages: conversationStateHolder.messagesFor(queuedTurn.scopeKey),
          mergeWithSelectedSession: sessionId.isNotEmpty,
          workingDirectory: workingDirectory,
          sourcePath: selectedSession?.sourcePath.trim() ?? '',
        );
        if (!projectionSaved) {
          agentWorkspaceSetLocalizedStatusMessage(
            '消息已发送，但本地会话记录保存失败。',
            'The message was sent, but its local conversation record could not be saved.',
          );
        }
        finishNewConversationDraft(
          conversationOwnerAgentId,
          queuedTurn.newConversationDraftToken,
        );
        unawaited(
          reloadSelectedConversationSessionsAfterSend(
            agent.target,
            preferredNativeSessionId: returnedSessionId,
          ),
        );
        newConversationWorkingDirectories =
            {...newConversationWorkingDirectories}
              ..remove(agent.target)
              ..remove(conversationOwnerAgentId);
        statusCaption = 'Agent chat';
        await clearConversationComposerAttachmentsForScope(
          queuedTurn.scopeKey,
          ifMatching: queuedTurn.attachments,
        );
        completedSuccessfully = true;
        break;
      }
    } on AgentDispatchStreamException catch (error) {
      lastError = firstTerminalFailureCode.isNotEmpty
          ? firstTerminalFailureCode
          : 'native_agent_${error.failureCode}';
      recordConversationTabSendOutcome(
        agentId: queuedTurn.agent.target,
        ok: false,
        failureCode: lastError,
      );
      agentWorkspaceSetLocalizedStatusMessage(
        'The send did not complete. Your input was preserved.',
        'The send did not complete. Your input was preserved.',
      );
      statusCaption = 'Agent chat';
    } catch (error) {
      lastError = firstTerminalFailureCode.isNotEmpty
          ? firstTerminalFailureCode
          : 'native_agent_transport_failed';
      recordConversationTabSendOutcome(
        agentId: queuedTurn.agent.target,
        ok: false,
        failureCode: lastError,
      );
      agentWorkspaceSetLocalizedStatusMessage(
        'The send did not complete. Your input was preserved.',
        'The send did not complete. Your input was preserved.',
      );
      statusCaption = 'Agent chat';
    } finally {
      isSendingConversationMessage = false;
      sendingConversationAgentId = '';
      sendingConversationSessionId = '';
      sendingConversationNativeSessionId = '';
      sendingConversationTurnId = '';
      _clearPersistentTurn();
      if (!agentWorkspaceDisposed) {
        agentWorkspaceNotifyConversationStructureChanged();
        agentWorkspaceNotifyStateChanged();
        conversationAttentionContextChanged();
      }
      if (agentWorkspaceDisposed) {
        // Disposal already cleared the queue; nothing to drain or report.
      } else if (completedSuccessfully ||
          conversationTurnCancellationRequested) {
        // A completed turn drains its follow-ups. A cancelled turn stops only
        // itself: the cancel already cleared the queue, so anything enqueued
        // afterwards is new user intent and must still drain instead of being
        // discarded by the cancelled turn's teardown.
        _scheduleNextConversationTurn();
      } else if (!conversationTurnQueue.isEmpty) {
        // The turn failed. Pending messages cannot keep sending on a session
        // whose last turn did not complete, so the queue is dropped — but
        // never silently: the user must see exactly how many messages were
        // discarded.
        final droppedCount = conversationTurnQueue.length;
        conversationTurnQueue.clear();
        agentWorkspaceSetLocalizedStatusMessage(
          '发送未完成，队列中的 $droppedCount 条消息已丢弃。',
          'The send did not complete. $droppedCount queued '
              '${droppedCount == 1 ? 'message was' : 'messages were'} dropped.',
        );
        statusCaption = 'Agent chat';
        agentWorkspaceNotifyStateChanged();
      }
    }
  }

  void _scheduleNextConversationTurn() {
    if (conversationTurnDrainScheduled ||
        conversationTurnQueue.isEmpty ||
        agentWorkspaceDisposed) {
      return;
    }
    conversationTurnDrainScheduled = true;
    scheduleMicrotask(() async {
      conversationTurnDrainScheduled = false;
      if (agentWorkspaceDisposed || isSendingConversationMessage) return;
      final next = conversationTurnQueue.removeFirst();
      if (next == null) return;
      if (next.awaitActiveSession) {
        conversationTurnQueue.clear();
        lastError = 'queued_conversation_session_unresolved';
        agentWorkspaceSetLocalizedStatusMessage(
          'A queued message could not bind to the completed native session. The queue was stopped.',
          'A queued message could not bind to the completed native session. The queue was stopped.',
        );
        statusCaption = 'Agent chat';
        agentWorkspaceNotifyStateChanged();
        return;
      }
      await _sendConversationTurn(next);
    });
  }
}
