import 'dart:convert';

enum ConversationPrincipalKind {
  human("human"),
  agent("agent"),
  unknown('');

  const ConversationPrincipalKind(this.wireName);
  final String wireName;

  static ConversationPrincipalKind fromWire(Object? value) {
    if (value is! String) return ConversationPrincipalKind.unknown;
    for (final candidate in ConversationPrincipalKind.values) {
      if (candidate != ConversationPrincipalKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationPrincipalKind.unknown;
  }
}

enum ConversationMembershipAccess {
  owner("owner"),
  member("member"),
  unknown('');

  const ConversationMembershipAccess(this.wireName);
  final String wireName;

  static ConversationMembershipAccess fromWire(Object? value) {
    if (value is! String) return ConversationMembershipAccess.unknown;
    for (final candidate in ConversationMembershipAccess.values) {
      if (candidate != ConversationMembershipAccess.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationMembershipAccess.unknown;
  }
}

enum ConversationMembershipStatus {
  active("active"),
  left("left"),
  unknown('');

  const ConversationMembershipStatus(this.wireName);
  final String wireName;

  static ConversationMembershipStatus fromWire(Object? value) {
    if (value is! String) return ConversationMembershipStatus.unknown;
    for (final candidate in ConversationMembershipStatus.values) {
      if (candidate != ConversationMembershipStatus.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationMembershipStatus.unknown;
  }
}

enum ConversationTurnState {
  pending("pending"),
  claimed("claimed"),
  running("running"),
  waitingForHuman("waiting-for-human"),
  succeeded("succeeded"),
  failed("failed"),
  interrupted("interrupted"),
  cancelled("cancelled"),
  unknown('');

  const ConversationTurnState(this.wireName);
  final String wireName;

  static ConversationTurnState fromWire(Object? value) {
    if (value is! String) return ConversationTurnState.unknown;
    for (final candidate in ConversationTurnState.values) {
      if (candidate != ConversationTurnState.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationTurnState.unknown;
  }
}

enum ConversationEventKind {
  message("message"),
  membershipChanged("membership-changed"),
  availability("availability"),
  conversationReset("conversation-reset"),
  unknown('');

  const ConversationEventKind(this.wireName);
  final String wireName;

  static ConversationEventKind fromWire(Object? value) {
    if (value is! String) return ConversationEventKind.unknown;
    for (final candidate in ConversationEventKind.values) {
      if (candidate != ConversationEventKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationEventKind.unknown;
  }
}

enum ConversationEventPartKind {
  text("text"),
  reasoning("reasoning"),
  toolCall("tool-call"),
  toolResult("tool-result"),
  artifact("artifact"),
  diagnostic("diagnostic"),
  metadata("metadata"),
  image("image"),
  unknown('');

  const ConversationEventPartKind(this.wireName);
  final String wireName;

  static ConversationEventPartKind fromWire(Object? value) {
    if (value is! String) return ConversationEventPartKind.unknown;
    for (final candidate in ConversationEventPartKind.values) {
      if (candidate != ConversationEventPartKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationEventPartKind.unknown;
  }
}

enum ConversationFailureCode {
  invalidRequest("invalid_request"),
  conversationNotFound("conversation_not_found"),
  membershipNotFound("membership_not_found"),
  eventAuthorNotActive("event_author_not_active"),
  eventAlreadyFinalized("event_already_finalized"),
  migrationRequired("migration_required"),
  migrationFailed("migration_failed"),
  runtimeUnavailable("runtime_unavailable"),
  unsupportedAction("unsupported_action"),
  profileIntentInvalid("profile_intent_invalid"),
  profileIntentLimit("profile_intent_limit"),
  profileRevisionStale("profile_revision_stale"),
  profileCandidateRejected("profile_candidate_rejected"),
  conversationRevisionStale("conversation_revision_stale"),
  conversationClearBlocked("conversation_clear_blocked"),
  localOwnerRequired("local_owner_required"),
  unknown('');

  const ConversationFailureCode(this.wireName);
  final String wireName;

  static ConversationFailureCode fromWire(Object? value) {
    if (value is! String) return ConversationFailureCode.unknown;
    for (final candidate in ConversationFailureCode.values) {
      if (candidate != ConversationFailureCode.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationFailureCode.unknown;
  }
}

enum ConversationActionKind {
  conversationCreate("conversation.create"),
  conversationRename("conversation.rename"),
  conversationArchive("conversation.archive"),
  conversationClear("conversation.clear"),
  conversationStrategySet("conversation.strategy.set"),
  conversationList("conversation.list"),
  conversationGet("conversation.get"),
  conversationEventsPage("conversation.events.page"),
  conversationEventsSearch("conversation.events.search"),
  conversationEventAppend("conversation.event.append"),
  conversationMessagePost("conversation.message.post"),
  conversationDispatchAfterPost("conversation.dispatch.after-post"),
  conversationEventPartAppend("conversation.event.part.append"),
  conversationEventFinalize("conversation.event.finalize"),
  conversationMembershipAdd("conversation.membership.add"),
  conversationMembershipAccessSet("conversation.membership.access.set"),
  conversationMembershipLeave("conversation.membership.leave"),
  conversationExport("conversation.export"),
  conversationImport("conversation.import"),
  conversationAssistantSet("conversation.assistant.set"),
  conversationProfileUpdate("conversation.profile.update"),
  conversationProfileGet("conversation.profile.get"),
  conversationProfileCandidates("conversation.profile.candidates"),
  conversationSubagentEdge("conversation.subagent.edge"),
  unknown('');

  const ConversationActionKind(this.wireName);
  final String wireName;

  static ConversationActionKind fromWire(Object? value) {
    if (value is! String) return ConversationActionKind.unknown;
    for (final candidate in ConversationActionKind.values) {
      if (candidate != ConversationActionKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ConversationActionKind.unknown;
  }
}

const String conversationBridgeSchemaVersion = 'lico.conversation.v1';
const int conversationBridgeMaxRequestBytes = 1048576;
const int conversationBridgeDefaultEventPageSize = 20;
const int conversationBridgeMaxEventPageSize = 100;

const String continuityBridgeSchemaVersion = "lico.continuous-assistant.v1";
const String continuitySpanEncoding = "utf8-byte-range";
const int continuityMaxPageSize = 50;
const int continuityMaxOrientationItems = 32;
const int continuityMaxRefs = 64;
const int continuityMaxIdBytes = 128;
const int continuityMaxLabelBytes = 256;
const int continuityMaxReasonBytes = 128;
const int continuityMaxDigestBytes = 128;

enum ContinuityMatterStatus {
  open("open"),
  archived("archived"),
  unrecognized('');

  const ContinuityMatterStatus(this.wireName);
  final String wireName;

  static ContinuityMatterStatus fromWire(Object? value) {
    if (value is! String) return ContinuityMatterStatus.unrecognized;
    for (final candidate in ContinuityMatterStatus.values) {
      if (candidate != ContinuityMatterStatus.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityMatterStatus.unrecognized;
  }
}

enum ContinuityAgreementScope {
  conversation("conversation"),
  matter("matter"),
  goal("goal"),
  unrecognized('');

  const ContinuityAgreementScope(this.wireName);
  final String wireName;

  static ContinuityAgreementScope fromWire(Object? value) {
    if (value is! String) return ContinuityAgreementScope.unrecognized;
    for (final candidate in ContinuityAgreementScope.values) {
      if (candidate != ContinuityAgreementScope.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityAgreementScope.unrecognized;
  }
}

enum ContinuityAgreementOrigin {
  userExplicit("user-explicit"),
  sourceFact("source-fact"),
  agentInference("agent-inference"),
  unrecognized('');

  const ContinuityAgreementOrigin(this.wireName);
  final String wireName;

  static ContinuityAgreementOrigin fromWire(Object? value) {
    if (value is! String) return ContinuityAgreementOrigin.unrecognized;
    for (final candidate in ContinuityAgreementOrigin.values) {
      if (candidate != ContinuityAgreementOrigin.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityAgreementOrigin.unrecognized;
  }
}

enum ContinuitySourceOwnerKind {
  event("event"),
  part("part"),
  span("span"),
  agreement("agreement"),
  goal("goal"),
  artifact("artifact"),
  knowledge("knowledge"),
  unrecognized('');

  const ContinuitySourceOwnerKind(this.wireName);
  final String wireName;

  static ContinuitySourceOwnerKind fromWire(Object? value) {
    if (value is! String) return ContinuitySourceOwnerKind.unrecognized;
    for (final candidate in ContinuitySourceOwnerKind.values) {
      if (candidate != ContinuitySourceOwnerKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuitySourceOwnerKind.unrecognized;
  }
}

enum ContinuitySourceValidity {
  current("current"),
  stale("stale"),
  revoked("revoked"),
  unknown("unknown"),
  unrecognized('');

  const ContinuitySourceValidity(this.wireName);
  final String wireName;

  static ContinuitySourceValidity fromWire(Object? value) {
    if (value is! String) return ContinuitySourceValidity.unrecognized;
    for (final candidate in ContinuitySourceValidity.values) {
      if (candidate != ContinuitySourceValidity.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuitySourceValidity.unrecognized;
  }
}

enum ContinuityVisibilityScope {
  conversation("conversation"),
  matter("matter"),
  goal("goal"),
  unrecognized('');

  const ContinuityVisibilityScope(this.wireName);
  final String wireName;

  static ContinuityVisibilityScope fromWire(Object? value) {
    if (value is! String) return ContinuityVisibilityScope.unrecognized;
    for (final candidate in ContinuityVisibilityScope.values) {
      if (candidate != ContinuityVisibilityScope.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityVisibilityScope.unrecognized;
  }
}

enum ContinuitySpeechAct {
  question("question"),
  exploration("exploration"),
  delegation("delegation"),
  correction("correction"),
  approval("approval"),
  pause("pause"),
  cancellation("cancellation"),
  reference("reference"),
  quotation("quotation"),
  hypothetical("hypothetical"),
  unrecognized('');

  const ContinuitySpeechAct(this.wireName);
  final String wireName;

  static ContinuitySpeechAct fromWire(Object? value) {
    if (value is! String) return ContinuitySpeechAct.unrecognized;
    for (final candidate in ContinuitySpeechAct.values) {
      if (candidate != ContinuitySpeechAct.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuitySpeechAct.unrecognized;
  }
}

enum ContinuityMatterSubject {
  newValue("new"),
  existing("existing"),
  resumed("resumed"),
  compound("compound"),
  unresolved("unresolved"),
  unrecognized('');

  const ContinuityMatterSubject(this.wireName);
  final String wireName;

  static ContinuityMatterSubject fromWire(Object? value) {
    if (value is! String) return ContinuityMatterSubject.unrecognized;
    for (final candidate in ContinuityMatterSubject.values) {
      if (candidate != ContinuityMatterSubject.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityMatterSubject.unrecognized;
  }
}

enum ContinuityGoalLifecycle {
  active("active"),
  waiting("waiting"),
  verifying("verifying"),
  achieved("achieved"),
  cancelled("cancelled"),
  superseded("superseded"),
  unrecognized('');

  const ContinuityGoalLifecycle(this.wireName);
  final String wireName;

  static ContinuityGoalLifecycle fromWire(Object? value) {
    if (value is! String) return ContinuityGoalLifecycle.unrecognized;
    for (final candidate in ContinuityGoalLifecycle.values) {
      if (candidate != ContinuityGoalLifecycle.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityGoalLifecycle.unrecognized;
  }
}

enum ContinuityGoalControl {
  enabled("enabled"),
  paused("paused"),
  cancelRequested("cancel-requested"),
  unrecognized('');

  const ContinuityGoalControl(this.wireName);
  final String wireName;

  static ContinuityGoalControl fromWire(Object? value) {
    if (value is! String) return ContinuityGoalControl.unrecognized;
    for (final candidate in ContinuityGoalControl.values) {
      if (candidate != ContinuityGoalControl.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityGoalControl.unrecognized;
  }
}

enum ContinuityOracleKind {
  machine("machine"),
  judgment("judgment"),
  user("user"),
  unrecognized('');

  const ContinuityOracleKind(this.wireName);
  final String wireName;

  static ContinuityOracleKind fromWire(Object? value) {
    if (value is! String) return ContinuityOracleKind.unrecognized;
    for (final candidate in ContinuityOracleKind.values) {
      if (candidate != ContinuityOracleKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityOracleKind.unrecognized;
  }
}

enum ContinuityEvidenceResult {
  pass("pass"),
  fail("fail"),
  unknown("unknown"),
  unrecognized('');

  const ContinuityEvidenceResult(this.wireName);
  final String wireName;

  static ContinuityEvidenceResult fromWire(Object? value) {
    if (value is! String) return ContinuityEvidenceResult.unrecognized;
    for (final candidate in ContinuityEvidenceResult.values) {
      if (candidate != ContinuityEvidenceResult.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityEvidenceResult.unrecognized;
  }
}

enum ContinuityVerificationKind {
  deterministic("deterministic"),
  judgment("judgment"),
  userAcceptance("user-acceptance"),
  unrecognized('');

  const ContinuityVerificationKind(this.wireName);
  final String wireName;

  static ContinuityVerificationKind fromWire(Object? value) {
    if (value is! String) return ContinuityVerificationKind.unrecognized;
    for (final candidate in ContinuityVerificationKind.values) {
      if (candidate != ContinuityVerificationKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityVerificationKind.unrecognized;
  }
}

enum ContinuityContextTransition {
  continueValue("continue"),
  compact("compact"),
  fork("fork"),
  newValue("new"),
  rehydrate("rehydrate"),
  unrecognized('');

  const ContinuityContextTransition(this.wireName);
  final String wireName;

  static ContinuityContextTransition fromWire(Object? value) {
    if (value is! String) return ContinuityContextTransition.unrecognized;
    for (final candidate in ContinuityContextTransition.values) {
      if (candidate != ContinuityContextTransition.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityContextTransition.unrecognized;
  }
}

enum ContinuityWorkContextStatus {
  bound("bound"),
  legacy("legacy"),
  lost("lost"),
  replaced("replaced"),
  unrecognized('');

  const ContinuityWorkContextStatus(this.wireName);
  final String wireName;

  static ContinuityWorkContextStatus fromWire(Object? value) {
    if (value is! String) return ContinuityWorkContextStatus.unrecognized;
    for (final candidate in ContinuityWorkContextStatus.values) {
      if (candidate != ContinuityWorkContextStatus.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityWorkContextStatus.unrecognized;
  }
}

enum ContinuityCapabilitySupport {
  supported("supported"),
  unsupported("unsupported"),
  unverified("unverified"),
  temporarilyUnavailable("temporarily-unavailable"),
  unrecognized('');

  const ContinuityCapabilitySupport(this.wireName);
  final String wireName;

  static ContinuityCapabilitySupport fromWire(Object? value) {
    if (value is! String) return ContinuityCapabilitySupport.unrecognized;
    for (final candidate in ContinuityCapabilitySupport.values) {
      if (candidate != ContinuityCapabilitySupport.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityCapabilitySupport.unrecognized;
  }
}

enum ContinuityQualificationResult {
  qualified("qualified"),
  unqualified("unqualified"),
  unknown("unknown"),
  stale("stale"),
  unrecognized('');

  const ContinuityQualificationResult(this.wireName);
  final String wireName;

  static ContinuityQualificationResult fromWire(Object? value) {
    if (value is! String) return ContinuityQualificationResult.unrecognized;
    for (final candidate in ContinuityQualificationResult.values) {
      if (candidate != ContinuityQualificationResult.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityQualificationResult.unrecognized;
  }
}

enum ContinuityDatasetSplit {
  development("development"),
  calibration("calibration"),
  heldout("heldout"),
  unrecognized('');

  const ContinuityDatasetSplit(this.wireName);
  final String wireName;

  static ContinuityDatasetSplit fromWire(Object? value) {
    if (value is! String) return ContinuityDatasetSplit.unrecognized;
    for (final candidate in ContinuityDatasetSplit.values) {
      if (candidate != ContinuityDatasetSplit.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityDatasetSplit.unrecognized;
  }
}

enum ContinuityFollowThroughKind {
  none("none"),
  immediate("immediate"),
  durable("durable"),
  unrecognized('');

  const ContinuityFollowThroughKind(this.wireName);
  final String wireName;

  static ContinuityFollowThroughKind fromWire(Object? value) {
    if (value is! String) return ContinuityFollowThroughKind.unrecognized;
    for (final candidate in ContinuityFollowThroughKind.values) {
      if (candidate != ContinuityFollowThroughKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityFollowThroughKind.unrecognized;
  }
}

enum ContinuityTaskListingKind {
  root("root"),
  childTask("child-task"),
  unrecognized('');

  const ContinuityTaskListingKind(this.wireName);
  final String wireName;

  static ContinuityTaskListingKind fromWire(Object? value) {
    if (value is! String) return ContinuityTaskListingKind.unrecognized;
    for (final candidate in ContinuityTaskListingKind.values) {
      if (candidate != ContinuityTaskListingKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityTaskListingKind.unrecognized;
  }
}

enum ContinuityParentGrantStatus {
  admitted("admitted"),
  revoked("revoked"),
  exhausted("exhausted"),
  unrecognized('');

  const ContinuityParentGrantStatus(this.wireName);
  final String wireName;

  static ContinuityParentGrantStatus fromWire(Object? value) {
    if (value is! String) return ContinuityParentGrantStatus.unrecognized;
    for (final candidate in ContinuityParentGrantStatus.values) {
      if (candidate != ContinuityParentGrantStatus.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityParentGrantStatus.unrecognized;
  }
}

enum ContinuityClosureAuthorityKind {
  goalEvaluation("goal-evaluation"),
  userAcceptance("user-acceptance"),
  unrecognized('');

  const ContinuityClosureAuthorityKind(this.wireName);
  final String wireName;

  static ContinuityClosureAuthorityKind fromWire(Object? value) {
    if (value is! String) return ContinuityClosureAuthorityKind.unrecognized;
    for (final candidate in ContinuityClosureAuthorityKind.values) {
      if (candidate != ContinuityClosureAuthorityKind.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityClosureAuthorityKind.unrecognized;
  }
}

enum ContinuityFailureCode {
  invalidRequest("invalid_request"),
  staleRevision("stale_revision"),
  designationChanged("designation_changed"),
  scopeDenied("scope_denied"),
  sourceUnavailable("source_unavailable"),
  sourceRevoked("source_revoked"),
  agreementConflict("agreement_conflict"),
  invalidSpan("invalid_span"),
  idempotencyConflict("idempotency_conflict"),
  qualificationUnknown("qualification_unknown"),
  qualificationStale("qualification_stale"),
  budgetExhausted("budget_exhausted"),
  unsupportedCapability("unsupported_capability"),
  nativeBindingLost("native_binding_lost"),
  nativeIsolationUnverified("native_isolation_unverified"),
  writerBusy("writer_busy"),
  reconciliationRequired("reconciliation_required"),
  approvalRequired("approval_required"),
  identityConflict("identity_conflict"),
  prematureClosure("premature_closure"),
  unrecognized('');

  const ContinuityFailureCode(this.wireName);
  final String wireName;

  static ContinuityFailureCode fromWire(Object? value) {
    if (value is! String) return ContinuityFailureCode.unrecognized;
    for (final candidate in ContinuityFailureCode.values) {
      if (candidate != ContinuityFailureCode.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityFailureCode.unrecognized;
  }
}

enum ContinuityFailureStage {
  continuityParse("continuity/parse"),
  continuityAdmission("continuity/admission"),
  continuityCommit("continuity/commit"),
  continuityEffects("continuity/effects"),
  continuityNative("continuity/native"),
  continuityQualification("continuity/qualification"),
  unrecognized('');

  const ContinuityFailureStage(this.wireName);
  final String wireName;

  static ContinuityFailureStage fromWire(Object? value) {
    if (value is! String) return ContinuityFailureStage.unrecognized;
    for (final candidate in ContinuityFailureStage.values) {
      if (candidate != ContinuityFailureStage.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityFailureStage.unrecognized;
  }
}

enum ContinuityRecoveryClass {
  correctRequest("correct_request"),
  recomputeProposal("recompute_proposal"),
  reconcileEffects("reconcile_effects"),
  reviewOrWait("review_or_wait"),
  obtainApproval("obtain_approval"),
  unrecognized('');

  const ContinuityRecoveryClass(this.wireName);
  final String wireName;

  static ContinuityRecoveryClass fromWire(Object? value) {
    if (value is! String) return ContinuityRecoveryClass.unrecognized;
    for (final candidate in ContinuityRecoveryClass.values) {
      if (candidate != ContinuityRecoveryClass.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityRecoveryClass.unrecognized;
  }
}

enum ContinuityEffectClass {
  none("none"),
  unknown("unknown"),
  unrecognized('');

  const ContinuityEffectClass(this.wireName);
  final String wireName;

  static ContinuityEffectClass fromWire(Object? value) {
    if (value is! String) return ContinuityEffectClass.unrecognized;
    for (final candidate in ContinuityEffectClass.values) {
      if (candidate != ContinuityEffectClass.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityEffectClass.unrecognized;
  }
}

enum ContinuityDecisionLayer {
  semanticProposal("semantic-proposal"),
  admission("admission"),
  effects("effects"),
  unrecognized('');

  const ContinuityDecisionLayer(this.wireName);
  final String wireName;

  static ContinuityDecisionLayer fromWire(Object? value) {
    if (value is! String) return ContinuityDecisionLayer.unrecognized;
    for (final candidate in ContinuityDecisionLayer.values) {
      if (candidate != ContinuityDecisionLayer.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityDecisionLayer.unrecognized;
  }
}

enum ContinuityCommand {
  applyInterpretation("apply-interpretation"),
  correctAssociation("correct-association"),
  reviseAgreement("revise-agreement"),
  proposeCriterionChange("propose-criterion-change"),
  pauseGoal("pause-goal"),
  resumeGoal("resume-goal"),
  requestCancel("request-cancel"),
  acceptEvidence("accept-evidence"),
  closeGoal("close-goal"),
  replaceAssistant("replace-assistant"),
  admitTaskChild("admit-task-child"),
  listPendingCompletionNotices("list-pending-completion-notices"),
  ackCompletionNotices("ack-completion-notices"),
  resolveCompletionNotice("resolve-completion-notice"),
  unrecognized('');

  const ContinuityCommand(this.wireName);
  final String wireName;

  static ContinuityCommand fromWire(Object? value) {
    if (value is! String) return ContinuityCommand.unrecognized;
    for (final candidate in ContinuityCommand.values) {
      if (candidate != ContinuityCommand.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityCommand.unrecognized;
  }
}

enum ContinuityPort {
  continuityRead("continuity-read"),
  interpretation("interpretation"),
  continuityCommit("continuity-commit"),
  contextComposition("context-composition"),
  nativeWorkContext("native-work-context"),
  goalEvaluation("goal-evaluation"),
  followUp("follow-up"),
  qualification("qualification"),
  discoveredKnowledge("discovered-knowledge"),
  unrecognized('');

  const ContinuityPort(this.wireName);
  final String wireName;

  static ContinuityPort fromWire(Object? value) {
    if (value is! String) return ContinuityPort.unrecognized;
    for (final candidate in ContinuityPort.values) {
      if (candidate != ContinuityPort.unrecognized &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ContinuityPort.unrecognized;
  }
}

final class ContinuityContractException implements Exception {
  const ContinuityContractException(this.code);
  final ContinuityFailureCode code;
}

void _continuityRejectUnknownKeys(
  Map<Object?, Object?> json,
  Set<String> allowed,
) {
  for (final key in json.keys) {
    if (key is! String || !allowed.contains(key)) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
  }
}

String _continuityString(Object? value) {
  if (value is String) return value;
  throw const ContinuityContractException(ContinuityFailureCode.invalidRequest);
}

int _continuityInt(Object? value) {
  if (value is int) return value;
  throw const ContinuityContractException(ContinuityFailureCode.invalidRequest);
}

bool _continuityBool(Object? value) {
  if (value is bool) return value;
  throw const ContinuityContractException(ContinuityFailureCode.invalidRequest);
}

List<Object?> _continuityList(Object? value) {
  if (value is List) return List<Object?>.from(value);
  throw const ContinuityContractException(ContinuityFailureCode.invalidRequest);
}

bool continuityUtf8SpanIsValid(String text, int startByte, int endByte) {
  final bytes = utf8.encode(text);
  if (startByte < 0 || endByte < startByte || endByte > bytes.length) {
    return false;
  }
  return _continuityUtf8Boundary(bytes, startByte) &&
      _continuityUtf8Boundary(bytes, endByte);
}

bool _continuityUtf8Boundary(List<int> bytes, int index) {
  if (index == 0 || index == bytes.length) return true;
  return (bytes[index] & 0xc0) != 0x80;
}

final class ContinuityUtf8ByteSpan {
  const ContinuityUtf8ByteSpan({
    required this.startByte,
    required this.endByte,
  });

  factory ContinuityUtf8ByteSpan.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {"startByte", "endByte"});
    return ContinuityUtf8ByteSpan(
      startByte: _continuityInt(json["startByte"]),
      endByte: _continuityInt(json["endByte"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["startByte"] = startByte;
    json["endByte"] = endByte;
    return json;
  }

  final int startByte;
  final int endByte;
}

final class ContinuitySourceRef {
  const ContinuitySourceRef({
    required this.ownerKind,
    required this.opaqueId,
    this.partId,
    this.span,
    required this.sourceRevision,
    required this.digest,
    required this.visibilityScope,
    required this.validity,
  });

  factory ContinuitySourceRef.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "ownerKind",
      "opaqueId",
      "partId",
      "span",
      "sourceRevision",
      "digest",
      "visibilityScope",
      "validity",
    });
    return ContinuitySourceRef(
      ownerKind: (() {
        final parsed = ContinuitySourceOwnerKind.fromWire(json["ownerKind"]);
        if (parsed == ContinuitySourceOwnerKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      opaqueId: _continuityString(json["opaqueId"]),
      partId: json.containsKey("partId") && json["partId"] != null
          ? _continuityString(json["partId"])
          : null,
      span: json.containsKey("span") && json["span"] != null
          ? ContinuityUtf8ByteSpan.parse(json["span"])
          : null,
      sourceRevision: _continuityInt(json["sourceRevision"]),
      digest: _continuityString(json["digest"]),
      visibilityScope: (() {
        final parsed = ContinuityVisibilityScope.fromWire(
          json["visibilityScope"],
        );
        if (parsed == ContinuityVisibilityScope.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      validity: (() {
        final parsed = ContinuitySourceValidity.fromWire(json["validity"]);
        if (parsed == ContinuitySourceValidity.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["ownerKind"] = ownerKind.wireName;
    json["opaqueId"] = opaqueId;
    if (partId != null) {
      json["partId"] = partId!;
    }
    if (span != null) {
      json["span"] = span!.toJson();
    }
    json["sourceRevision"] = sourceRevision;
    json["digest"] = digest;
    json["visibilityScope"] = visibilityScope.wireName;
    json["validity"] = validity.wireName;
    return json;
  }

  final ContinuitySourceOwnerKind ownerKind;
  final String opaqueId;
  final String? partId;
  final ContinuityUtf8ByteSpan? span;
  final int sourceRevision;
  final String digest;
  final ContinuityVisibilityScope visibilityScope;
  final ContinuitySourceValidity validity;
}

final class ContinuityWriteEnvelope {
  const ContinuityWriteEnvelope({
    required this.conversationId,
    required this.sourceEventRefs,
    required this.observedRevision,
    required this.designationEpoch,
    required this.requestId,
  });

  factory ContinuityWriteEnvelope.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "conversationId",
      "sourceEventRefs",
      "observedRevision",
      "designationEpoch",
      "requestId",
    });
    return ContinuityWriteEnvelope(
      conversationId: _continuityString(json["conversationId"]),
      sourceEventRefs: _continuityList(
        json["sourceEventRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      observedRevision: _continuityInt(json["observedRevision"]),
      designationEpoch: _continuityInt(json["designationEpoch"]),
      requestId: _continuityString(json["requestId"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["conversationId"] = conversationId;
    json["sourceEventRefs"] = sourceEventRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["observedRevision"] = observedRevision;
    json["designationEpoch"] = designationEpoch;
    json["requestId"] = requestId;
    return json;
  }

  final String conversationId;
  final List<ContinuitySourceRef> sourceEventRefs;
  final int observedRevision;
  final int designationEpoch;
  final String requestId;
}

final class ContinuityCommitBasis {
  const ContinuityCommitBasis({
    required this.conversationId,
    required this.revision,
    required this.designationEpoch,
    this.assistantMembershipId,
  });

  factory ContinuityCommitBasis.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "conversationId",
      "revision",
      "designationEpoch",
      "assistantMembershipId",
    });
    return ContinuityCommitBasis(
      conversationId: _continuityString(json["conversationId"]),
      revision: _continuityInt(json["revision"]),
      designationEpoch: _continuityInt(json["designationEpoch"]),
      assistantMembershipId:
          json.containsKey("assistantMembershipId") &&
              json["assistantMembershipId"] != null
          ? _continuityString(json["assistantMembershipId"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["conversationId"] = conversationId;
    json["revision"] = revision;
    json["designationEpoch"] = designationEpoch;
    if (assistantMembershipId != null) {
      json["assistantMembershipId"] = assistantMembershipId!;
    }
    return json;
  }

  final String conversationId;
  final int revision;
  final int designationEpoch;
  final String? assistantMembershipId;
}

final class ContinuityMatter {
  const ContinuityMatter({
    required this.id,
    required this.conversationId,
    required this.revision,
    required this.label,
    required this.associationRefs,
    required this.createdEvent,
    required this.status,
  });

  factory ContinuityMatter.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "id",
      "conversationId",
      "revision",
      "label",
      "associationRefs",
      "createdEvent",
      "status",
    });
    return ContinuityMatter(
      id: _continuityString(json["id"]),
      conversationId: _continuityString(json["conversationId"]),
      revision: _continuityInt(json["revision"]),
      label: _continuityString(json["label"]),
      associationRefs: _continuityList(
        json["associationRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      createdEvent: ContinuitySourceRef.parse(json["createdEvent"]),
      status: (() {
        final parsed = ContinuityMatterStatus.fromWire(json["status"]);
        if (parsed == ContinuityMatterStatus.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["id"] = id;
    json["conversationId"] = conversationId;
    json["revision"] = revision;
    json["label"] = label;
    json["associationRefs"] = associationRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["createdEvent"] = createdEvent.toJson();
    json["status"] = status.wireName;
    return json;
  }

  final String id;
  final String conversationId;
  final int revision;
  final String label;
  final List<ContinuitySourceRef> associationRefs;
  final ContinuitySourceRef createdEvent;
  final ContinuityMatterStatus status;
}

final class ContinuityMatterAssociation {
  const ContinuityMatterAssociation({
    required this.matterId,
    required this.sourceRef,
    required this.associationRevision,
    required this.proposedBy,
    required this.reasonCode,
    this.supersedes,
  });

  factory ContinuityMatterAssociation.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "matterId",
      "sourceRef",
      "associationRevision",
      "proposedBy",
      "reasonCode",
      "supersedes",
    });
    return ContinuityMatterAssociation(
      matterId: _continuityString(json["matterId"]),
      sourceRef: ContinuitySourceRef.parse(json["sourceRef"]),
      associationRevision: _continuityInt(json["associationRevision"]),
      proposedBy: _continuityString(json["proposedBy"]),
      reasonCode: _continuityString(json["reasonCode"]),
      supersedes: json.containsKey("supersedes") && json["supersedes"] != null
          ? _continuityInt(json["supersedes"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["matterId"] = matterId;
    json["sourceRef"] = sourceRef.toJson();
    json["associationRevision"] = associationRevision;
    json["proposedBy"] = proposedBy;
    json["reasonCode"] = reasonCode;
    if (supersedes != null) {
      json["supersedes"] = supersedes!;
    }
    return json;
  }

  final String matterId;
  final ContinuitySourceRef sourceRef;
  final int associationRevision;
  final String proposedBy;
  final String reasonCode;
  final int? supersedes;
}

final class ContinuityAgreement {
  const ContinuityAgreement({
    required this.id,
    required this.scope,
    required this.statementRef,
    required this.origin,
    required this.effectiveRevision,
    this.supersedes,
    required this.validFrom,
    this.validUntil,
    required this.revocationGeneration,
  });

  factory ContinuityAgreement.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "id",
      "scope",
      "statementRef",
      "origin",
      "effectiveRevision",
      "supersedes",
      "validFrom",
      "validUntil",
      "revocationGeneration",
    });
    return ContinuityAgreement(
      id: _continuityString(json["id"]),
      scope: (() {
        final parsed = ContinuityAgreementScope.fromWire(json["scope"]);
        if (parsed == ContinuityAgreementScope.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      statementRef: ContinuitySourceRef.parse(json["statementRef"]),
      origin: (() {
        final parsed = ContinuityAgreementOrigin.fromWire(json["origin"]);
        if (parsed == ContinuityAgreementOrigin.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      effectiveRevision: _continuityInt(json["effectiveRevision"]),
      supersedes: json.containsKey("supersedes") && json["supersedes"] != null
          ? _continuityInt(json["supersedes"])
          : null,
      validFrom: _continuityInt(json["validFrom"]),
      validUntil: json.containsKey("validUntil") && json["validUntil"] != null
          ? _continuityInt(json["validUntil"])
          : null,
      revocationGeneration: _continuityInt(json["revocationGeneration"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["id"] = id;
    json["scope"] = scope.wireName;
    json["statementRef"] = statementRef.toJson();
    json["origin"] = origin.wireName;
    json["effectiveRevision"] = effectiveRevision;
    if (supersedes != null) {
      json["supersedes"] = supersedes!;
    }
    json["validFrom"] = validFrom;
    if (validUntil != null) {
      json["validUntil"] = validUntil!;
    }
    json["revocationGeneration"] = revocationGeneration;
    return json;
  }

  final String id;
  final ContinuityAgreementScope scope;
  final ContinuitySourceRef statementRef;
  final ContinuityAgreementOrigin origin;
  final int effectiveRevision;
  final int? supersedes;
  final int validFrom;
  final int? validUntil;
  final int revocationGeneration;
}

final class ContinuityCriterion {
  const ContinuityCriterion({
    required this.id,
    required this.descriptionRef,
    required this.required,
    required this.oracleKind,
    required this.artifactVersionRule,
    required this.freshnessRule,
    required this.evaluatorPolicy,
  });

  factory ContinuityCriterion.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "id",
      "descriptionRef",
      "required",
      "oracleKind",
      "artifactVersionRule",
      "freshnessRule",
      "evaluatorPolicy",
    });
    return ContinuityCriterion(
      id: _continuityString(json["id"]),
      descriptionRef: ContinuitySourceRef.parse(json["descriptionRef"]),
      required: _continuityBool(json["required"]),
      oracleKind: (() {
        final parsed = ContinuityOracleKind.fromWire(json["oracleKind"]);
        if (parsed == ContinuityOracleKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      artifactVersionRule: _continuityString(json["artifactVersionRule"]),
      freshnessRule: _continuityString(json["freshnessRule"]),
      evaluatorPolicy: _continuityString(json["evaluatorPolicy"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["id"] = id;
    json["descriptionRef"] = descriptionRef.toJson();
    json["required"] = required;
    json["oracleKind"] = oracleKind.wireName;
    json["artifactVersionRule"] = artifactVersionRule;
    json["freshnessRule"] = freshnessRule;
    json["evaluatorPolicy"] = evaluatorPolicy;
    return json;
  }

  final String id;
  final ContinuitySourceRef descriptionRef;
  final bool required;
  final ContinuityOracleKind oracleKind;
  final String artifactVersionRule;
  final String freshnessRule;
  final String evaluatorPolicy;
}

final class ContinuityGoalContract {
  const ContinuityGoalContract({
    required this.id,
    required this.matterId,
    required this.sourceIntentRefs,
    required this.contractRevision,
    required this.expectedResult,
    required this.criteria,
    required this.scopeRefs,
    required this.responsibleRoleRef,
    required this.resourceEnvelopeRef,
    required this.acceptanceMethod,
    required this.createdEvent,
  });

  factory ContinuityGoalContract.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "id",
      "matterId",
      "sourceIntentRefs",
      "contractRevision",
      "expectedResult",
      "criteria",
      "scopeRefs",
      "responsibleRoleRef",
      "resourceEnvelopeRef",
      "acceptanceMethod",
      "createdEvent",
    });
    return ContinuityGoalContract(
      id: _continuityString(json["id"]),
      matterId: _continuityString(json["matterId"]),
      sourceIntentRefs: _continuityList(
        json["sourceIntentRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      contractRevision: _continuityInt(json["contractRevision"]),
      expectedResult: _continuityString(json["expectedResult"]),
      criteria: _continuityList(
        json["criteria"],
      ).map((item) => ContinuityCriterion.parse(item)).toList(growable: false),
      scopeRefs: _continuityList(
        json["scopeRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      responsibleRoleRef: _continuityString(json["responsibleRoleRef"]),
      resourceEnvelopeRef: _continuityString(json["resourceEnvelopeRef"]),
      acceptanceMethod: _continuityString(json["acceptanceMethod"]),
      createdEvent: ContinuitySourceRef.parse(json["createdEvent"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["id"] = id;
    json["matterId"] = matterId;
    json["sourceIntentRefs"] = sourceIntentRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["contractRevision"] = contractRevision;
    json["expectedResult"] = expectedResult;
    json["criteria"] = criteria
        .map((item) => item.toJson())
        .toList(growable: false);
    json["scopeRefs"] = scopeRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["responsibleRoleRef"] = responsibleRoleRef;
    json["resourceEnvelopeRef"] = resourceEnvelopeRef;
    json["acceptanceMethod"] = acceptanceMethod;
    json["createdEvent"] = createdEvent.toJson();
    return json;
  }

  final String id;
  final String matterId;
  final List<ContinuitySourceRef> sourceIntentRefs;
  final int contractRevision;
  final String expectedResult;
  final List<ContinuityCriterion> criteria;
  final List<ContinuitySourceRef> scopeRefs;
  final String responsibleRoleRef;
  final String resourceEnvelopeRef;
  final String acceptanceMethod;
  final ContinuitySourceRef createdEvent;
}

final class ContinuityEvidenceRef {
  const ContinuityEvidenceRef({
    required this.source,
    required this.issuer,
    required this.subjectVersion,
    required this.criterionId,
    required this.observedAt,
    required this.result,
    required this.verificationKind,
    required this.scope,
    required this.validity,
  });

  factory ContinuityEvidenceRef.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "source",
      "issuer",
      "subjectVersion",
      "criterionId",
      "observedAt",
      "result",
      "verificationKind",
      "scope",
      "validity",
    });
    return ContinuityEvidenceRef(
      source: ContinuitySourceRef.parse(json["source"]),
      issuer: _continuityString(json["issuer"]),
      subjectVersion: _continuityInt(json["subjectVersion"]),
      criterionId: _continuityString(json["criterionId"]),
      observedAt: _continuityInt(json["observedAt"]),
      result: (() {
        final parsed = ContinuityEvidenceResult.fromWire(json["result"]);
        if (parsed == ContinuityEvidenceResult.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      verificationKind: (() {
        final parsed = ContinuityVerificationKind.fromWire(
          json["verificationKind"],
        );
        if (parsed == ContinuityVerificationKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      scope: (() {
        final parsed = ContinuityVisibilityScope.fromWire(json["scope"]);
        if (parsed == ContinuityVisibilityScope.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      validity: (() {
        final parsed = ContinuitySourceValidity.fromWire(json["validity"]);
        if (parsed == ContinuitySourceValidity.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["source"] = source.toJson();
    json["issuer"] = issuer;
    json["subjectVersion"] = subjectVersion;
    json["criterionId"] = criterionId;
    json["observedAt"] = observedAt;
    json["result"] = result.wireName;
    json["verificationKind"] = verificationKind.wireName;
    json["scope"] = scope.wireName;
    json["validity"] = validity.wireName;
    return json;
  }

  final ContinuitySourceRef source;
  final String issuer;
  final int subjectVersion;
  final String criterionId;
  final int observedAt;
  final ContinuityEvidenceResult result;
  final ContinuityVerificationKind verificationKind;
  final ContinuityVisibilityScope scope;
  final ContinuitySourceValidity validity;
}

final class ContinuityGoalProgress {
  const ContinuityGoalProgress({
    required this.goalId,
    required this.revision,
    required this.lifecycle,
    required this.control,
    required this.criterionEvidenceRefs,
    required this.activeExecutionRefs,
    required this.blockers,
    this.nextAttention,
    this.closureRef,
  });

  factory ContinuityGoalProgress.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "goalId",
      "revision",
      "lifecycle",
      "control",
      "criterionEvidenceRefs",
      "activeExecutionRefs",
      "blockers",
      "nextAttention",
      "closureRef",
    });
    return ContinuityGoalProgress(
      goalId: _continuityString(json["goalId"]),
      revision: _continuityInt(json["revision"]),
      lifecycle: (() {
        final parsed = ContinuityGoalLifecycle.fromWire(json["lifecycle"]);
        if (parsed == ContinuityGoalLifecycle.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      control: (() {
        final parsed = ContinuityGoalControl.fromWire(json["control"]);
        if (parsed == ContinuityGoalControl.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      criterionEvidenceRefs: _continuityList(json["criterionEvidenceRefs"])
          .map((item) => ContinuityEvidenceRef.parse(item))
          .toList(growable: false),
      activeExecutionRefs: _continuityList(
        json["activeExecutionRefs"],
      ).map((item) => _continuityString(item)).toList(growable: false),
      blockers: _continuityList(
        json["blockers"],
      ).map((item) => _continuityString(item)).toList(growable: false),
      nextAttention:
          json.containsKey("nextAttention") && json["nextAttention"] != null
          ? ContinuityNextAttention.parse(json["nextAttention"])
          : null,
      closureRef: json.containsKey("closureRef") && json["closureRef"] != null
          ? ContinuitySourceRef.parse(json["closureRef"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["goalId"] = goalId;
    json["revision"] = revision;
    json["lifecycle"] = lifecycle.wireName;
    json["control"] = control.wireName;
    json["criterionEvidenceRefs"] = criterionEvidenceRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["activeExecutionRefs"] = activeExecutionRefs
        .map((item) => item)
        .toList(growable: false);
    json["blockers"] = blockers.map((item) => item).toList(growable: false);
    if (nextAttention != null) {
      json["nextAttention"] = nextAttention!.toJson();
    }
    if (closureRef != null) {
      json["closureRef"] = closureRef!.toJson();
    }
    return json;
  }

  final String goalId;
  final int revision;
  final ContinuityGoalLifecycle lifecycle;
  final ContinuityGoalControl control;
  final List<ContinuityEvidenceRef> criterionEvidenceRefs;
  final List<String> activeExecutionRefs;
  final List<String> blockers;
  final ContinuityNextAttention? nextAttention;
  final ContinuitySourceRef? closureRef;
}

final class ContinuityWorkContext {
  const ContinuityWorkContext({
    required this.conversationId,
    required this.membershipId,
    required this.matterId,
    required this.generation,
    required this.privateBindingRef,
    required this.capabilitySnapshotRef,
    required this.sourceManifestRef,
    required this.status,
    this.writerClaim,
    required this.lastReconciled,
  });

  factory ContinuityWorkContext.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "conversationId",
      "membershipId",
      "matterId",
      "generation",
      "privateBindingRef",
      "capabilitySnapshotRef",
      "sourceManifestRef",
      "status",
      "writerClaim",
      "lastReconciled",
    });
    return ContinuityWorkContext(
      conversationId: _continuityString(json["conversationId"]),
      membershipId: _continuityString(json["membershipId"]),
      matterId: _continuityString(json["matterId"]),
      generation: _continuityInt(json["generation"]),
      privateBindingRef: _continuityString(json["privateBindingRef"]),
      capabilitySnapshotRef: _continuityString(json["capabilitySnapshotRef"]),
      sourceManifestRef: _continuityString(json["sourceManifestRef"]),
      status: (() {
        final parsed = ContinuityWorkContextStatus.fromWire(json["status"]);
        if (parsed == ContinuityWorkContextStatus.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      writerClaim:
          json.containsKey("writerClaim") && json["writerClaim"] != null
          ? _continuityString(json["writerClaim"])
          : null,
      lastReconciled: _continuityInt(json["lastReconciled"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["conversationId"] = conversationId;
    json["membershipId"] = membershipId;
    json["matterId"] = matterId;
    json["generation"] = generation;
    json["privateBindingRef"] = privateBindingRef;
    json["capabilitySnapshotRef"] = capabilitySnapshotRef;
    json["sourceManifestRef"] = sourceManifestRef;
    json["status"] = status.wireName;
    if (writerClaim != null) {
      json["writerClaim"] = writerClaim!;
    }
    json["lastReconciled"] = lastReconciled;
    return json;
  }

  final String conversationId;
  final String membershipId;
  final String matterId;
  final int generation;
  final String privateBindingRef;
  final String capabilitySnapshotRef;
  final String sourceManifestRef;
  final ContinuityWorkContextStatus status;
  final String? writerClaim;
  final int lastReconciled;
}

final class ContinuityCommitmentProposal {
  const ContinuityCommitmentProposal({
    this.matterId,
    required this.subject,
    required this.expectedResult,
    required this.criteria,
    required this.createGoal,
  });

  factory ContinuityCommitmentProposal.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "matterId",
      "subject",
      "expectedResult",
      "criteria",
      "createGoal",
    });
    return ContinuityCommitmentProposal(
      matterId: json.containsKey("matterId") && json["matterId"] != null
          ? _continuityString(json["matterId"])
          : null,
      subject: (() {
        final parsed = ContinuityMatterSubject.fromWire(json["subject"]);
        if (parsed == ContinuityMatterSubject.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      expectedResult: _continuityString(json["expectedResult"]),
      criteria: _continuityList(
        json["criteria"],
      ).map((item) => ContinuityCriterion.parse(item)).toList(growable: false),
      createGoal: _continuityBool(json["createGoal"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    if (matterId != null) {
      json["matterId"] = matterId!;
    }
    json["subject"] = subject.wireName;
    json["expectedResult"] = expectedResult;
    json["criteria"] = criteria
        .map((item) => item.toJson())
        .toList(growable: false);
    json["createGoal"] = createGoal;
    return json;
  }

  final String? matterId;
  final ContinuityMatterSubject subject;
  final String expectedResult;
  final List<ContinuityCriterion> criteria;
  final bool createGoal;
}

final class ContinuityAgreementProposal {
  const ContinuityAgreementProposal({
    required this.scope,
    required this.statementRef,
    required this.origin,
  });

  factory ContinuityAgreementProposal.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "scope",
      "statementRef",
      "origin",
    });
    return ContinuityAgreementProposal(
      scope: (() {
        final parsed = ContinuityAgreementScope.fromWire(json["scope"]);
        if (parsed == ContinuityAgreementScope.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      statementRef: ContinuitySourceRef.parse(json["statementRef"]),
      origin: (() {
        final parsed = ContinuityAgreementOrigin.fromWire(json["origin"]);
        if (parsed == ContinuityAgreementOrigin.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["scope"] = scope.wireName;
    json["statementRef"] = statementRef.toJson();
    json["origin"] = origin.wireName;
    return json;
  }

  final ContinuityAgreementScope scope;
  final ContinuitySourceRef statementRef;
  final ContinuityAgreementOrigin origin;
}

final class ContinuityInterpretationProposal {
  const ContinuityInterpretationProposal({
    required this.envelope,
    required this.matterAssociations,
    required this.speechAct,
    required this.commitmentProposals,
    required this.agreementProposals,
    required this.capabilityNeeds,
    required this.uncertaintyReasons,
    required this.requestedReads,
    this.taskChildAdmission,
  });

  factory ContinuityInterpretationProposal.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "envelope",
      "matterAssociations",
      "speechAct",
      "commitmentProposals",
      "agreementProposals",
      "capabilityNeeds",
      "uncertaintyReasons",
      "requestedReads",
      "taskChildAdmission",
    });
    return ContinuityInterpretationProposal(
      envelope: ContinuityWriteEnvelope.parse(json["envelope"]),
      matterAssociations: _continuityList(json["matterAssociations"])
          .map((item) => ContinuityMatterAssociation.parse(item))
          .toList(growable: false),
      speechAct: (() {
        final parsed = ContinuitySpeechAct.fromWire(json["speechAct"]);
        if (parsed == ContinuitySpeechAct.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      commitmentProposals: _continuityList(json["commitmentProposals"])
          .map((item) => ContinuityCommitmentProposal.parse(item))
          .toList(growable: false),
      agreementProposals: _continuityList(json["agreementProposals"])
          .map((item) => ContinuityAgreementProposal.parse(item))
          .toList(growable: false),
      capabilityNeeds: _continuityList(
        json["capabilityNeeds"],
      ).map((item) => _continuityString(item)).toList(growable: false),
      uncertaintyReasons: _continuityList(
        json["uncertaintyReasons"],
      ).map((item) => _continuityString(item)).toList(growable: false),
      requestedReads: _continuityList(
        json["requestedReads"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      taskChildAdmission:
          json.containsKey("taskChildAdmission") &&
              json["taskChildAdmission"] != null
          ? ContinuityTaskChildAdmission.parse(json["taskChildAdmission"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["envelope"] = envelope.toJson();
    json["matterAssociations"] = matterAssociations
        .map((item) => item.toJson())
        .toList(growable: false);
    json["speechAct"] = speechAct.wireName;
    json["commitmentProposals"] = commitmentProposals
        .map((item) => item.toJson())
        .toList(growable: false);
    json["agreementProposals"] = agreementProposals
        .map((item) => item.toJson())
        .toList(growable: false);
    json["capabilityNeeds"] = capabilityNeeds
        .map((item) => item)
        .toList(growable: false);
    json["uncertaintyReasons"] = uncertaintyReasons
        .map((item) => item)
        .toList(growable: false);
    json["requestedReads"] = requestedReads
        .map((item) => item.toJson())
        .toList(growable: false);
    if (taskChildAdmission != null) {
      json["taskChildAdmission"] = taskChildAdmission!.toJson();
    }
    return json;
  }

  final ContinuityWriteEnvelope envelope;
  final List<ContinuityMatterAssociation> matterAssociations;
  final ContinuitySpeechAct speechAct;
  final List<ContinuityCommitmentProposal> commitmentProposals;
  final List<ContinuityAgreementProposal> agreementProposals;
  final List<String> capabilityNeeds;
  final List<String> uncertaintyReasons;
  final List<ContinuitySourceRef> requestedReads;
  final ContinuityTaskChildAdmission? taskChildAdmission;
}

final class ContinuityAssistantTurnResponse {
  const ContinuityAssistantTurnResponse({
    required this.replyText,
    required this.interpretationProposal,
  });

  factory ContinuityAssistantTurnResponse.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "replyText",
      "interpretationProposal",
    });
    return ContinuityAssistantTurnResponse(
      replyText: _continuityString(json["replyText"]),
      interpretationProposal: ContinuityInterpretationProposal.parse(
        json["interpretationProposal"],
      ),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["replyText"] = replyText;
    json["interpretationProposal"] = interpretationProposal.toJson();
    return json;
  }

  final String replyText;
  final ContinuityInterpretationProposal interpretationProposal;
}

final class ContinuityContextManifest {
  const ContinuityContextManifest({
    required this.invocationId,
    required this.sources,
    required this.agreementRevisions,
    required this.aclGeneration,
    required this.revocationGeneration,
    required this.recipientBinding,
    required this.tokenEstimate,
    required this.selectionReasonCodes,
    required this.contextTransition,
  });

  factory ContinuityContextManifest.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "invocationId",
      "sources",
      "agreementRevisions",
      "aclGeneration",
      "revocationGeneration",
      "recipientBinding",
      "tokenEstimate",
      "selectionReasonCodes",
      "contextTransition",
    });
    return ContinuityContextManifest(
      invocationId: _continuityString(json["invocationId"]),
      sources: _continuityList(
        json["sources"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      agreementRevisions: _continuityList(
        json["agreementRevisions"],
      ).map((item) => _continuityInt(item)).toList(growable: false),
      aclGeneration: _continuityInt(json["aclGeneration"]),
      revocationGeneration: _continuityInt(json["revocationGeneration"]),
      recipientBinding: _continuityString(json["recipientBinding"]),
      tokenEstimate: _continuityInt(json["tokenEstimate"]),
      selectionReasonCodes: _continuityList(
        json["selectionReasonCodes"],
      ).map((item) => _continuityString(item)).toList(growable: false),
      contextTransition: (() {
        final parsed = ContinuityContextTransition.fromWire(
          json["contextTransition"],
        );
        if (parsed == ContinuityContextTransition.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["invocationId"] = invocationId;
    json["sources"] = sources
        .map((item) => item.toJson())
        .toList(growable: false);
    json["agreementRevisions"] = agreementRevisions
        .map((item) => item)
        .toList(growable: false);
    json["aclGeneration"] = aclGeneration;
    json["revocationGeneration"] = revocationGeneration;
    json["recipientBinding"] = recipientBinding;
    json["tokenEstimate"] = tokenEstimate;
    json["selectionReasonCodes"] = selectionReasonCodes
        .map((item) => item)
        .toList(growable: false);
    json["contextTransition"] = contextTransition.wireName;
    return json;
  }

  final String invocationId;
  final List<ContinuitySourceRef> sources;
  final List<int> agreementRevisions;
  final int aclGeneration;
  final int revocationGeneration;
  final String recipientBinding;
  final int tokenEstimate;
  final List<String> selectionReasonCodes;
  final ContinuityContextTransition contextTransition;
}

final class ContinuityWake {
  const ContinuityWake({
    required this.logicalWakeId,
    required this.goalId,
    required this.causeRefs,
    this.dueAt,
    required this.reviewPolicy,
    required this.goalRevision,
    required this.epoch,
    required this.hostGeneration,
    this.claim,
    this.settlement,
  });

  factory ContinuityWake.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "logicalWakeId",
      "goalId",
      "causeRefs",
      "dueAt",
      "reviewPolicy",
      "goalRevision",
      "epoch",
      "hostGeneration",
      "claim",
      "settlement",
    });
    return ContinuityWake(
      logicalWakeId: _continuityString(json["logicalWakeId"]),
      goalId: _continuityString(json["goalId"]),
      causeRefs: _continuityList(
        json["causeRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      dueAt: json.containsKey("dueAt") && json["dueAt"] != null
          ? _continuityInt(json["dueAt"])
          : null,
      reviewPolicy: _continuityString(json["reviewPolicy"]),
      goalRevision: _continuityInt(json["goalRevision"]),
      epoch: _continuityInt(json["epoch"]),
      hostGeneration: _continuityInt(json["hostGeneration"]),
      claim: json.containsKey("claim") && json["claim"] != null
          ? _continuityString(json["claim"])
          : null,
      settlement: json.containsKey("settlement") && json["settlement"] != null
          ? _continuityString(json["settlement"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["logicalWakeId"] = logicalWakeId;
    json["goalId"] = goalId;
    json["causeRefs"] = causeRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    if (dueAt != null) {
      json["dueAt"] = dueAt!;
    }
    json["reviewPolicy"] = reviewPolicy;
    json["goalRevision"] = goalRevision;
    json["epoch"] = epoch;
    json["hostGeneration"] = hostGeneration;
    if (claim != null) {
      json["claim"] = claim!;
    }
    if (settlement != null) {
      json["settlement"] = settlement!;
    }
    return json;
  }

  final String logicalWakeId;
  final String goalId;
  final List<ContinuitySourceRef> causeRefs;
  final int? dueAt;
  final String reviewPolicy;
  final int goalRevision;
  final int epoch;
  final int hostGeneration;
  final String? claim;
  final String? settlement;
}

final class ContinuityCandidateIdentity {
  const ContinuityCandidateIdentity({
    required this.modelDigest,
    required this.reasoningDigest,
    required this.promptDigest,
    required this.skillDigest,
    required this.contextPolicyDigest,
    required this.toolContractDigest,
    required this.adapterRuntimeDigest,
    required this.datasetVersion,
    required this.policyRevision,
  });

  factory ContinuityCandidateIdentity.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "modelDigest",
      "reasoningDigest",
      "promptDigest",
      "skillDigest",
      "contextPolicyDigest",
      "toolContractDigest",
      "adapterRuntimeDigest",
      "datasetVersion",
      "policyRevision",
    });
    return ContinuityCandidateIdentity(
      modelDigest: _continuityString(json["modelDigest"]),
      reasoningDigest: _continuityString(json["reasoningDigest"]),
      promptDigest: _continuityString(json["promptDigest"]),
      skillDigest: _continuityString(json["skillDigest"]),
      contextPolicyDigest: _continuityString(json["contextPolicyDigest"]),
      toolContractDigest: _continuityString(json["toolContractDigest"]),
      adapterRuntimeDigest: _continuityString(json["adapterRuntimeDigest"]),
      datasetVersion: _continuityString(json["datasetVersion"]),
      policyRevision: _continuityString(json["policyRevision"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["modelDigest"] = modelDigest;
    json["reasoningDigest"] = reasoningDigest;
    json["promptDigest"] = promptDigest;
    json["skillDigest"] = skillDigest;
    json["contextPolicyDigest"] = contextPolicyDigest;
    json["toolContractDigest"] = toolContractDigest;
    json["adapterRuntimeDigest"] = adapterRuntimeDigest;
    json["datasetVersion"] = datasetVersion;
    json["policyRevision"] = policyRevision;
    return json;
  }

  final String modelDigest;
  final String reasoningDigest;
  final String promptDigest;
  final String skillDigest;
  final String contextPolicyDigest;
  final String toolContractDigest;
  final String adapterRuntimeDigest;
  final String datasetVersion;
  final String policyRevision;
}

final class ContinuityParentCardAnchor {
  const ContinuityParentCardAnchor({
    required this.parentConversationId,
    required this.eventId,
    required this.sequence,
    this.partId,
  });

  factory ContinuityParentCardAnchor.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "parentConversationId",
      "eventId",
      "sequence",
      "partId",
    });
    return ContinuityParentCardAnchor(
      parentConversationId: _continuityString(json["parentConversationId"]),
      eventId: _continuityString(json["eventId"]),
      sequence: _continuityInt(json["sequence"]),
      partId: json.containsKey("partId") && json["partId"] != null
          ? _continuityString(json["partId"])
          : null,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["parentConversationId"] = parentConversationId;
    json["eventId"] = eventId;
    json["sequence"] = sequence;
    if (partId != null) {
      json["partId"] = partId!;
    }
    return json;
  }

  final String parentConversationId;
  final String eventId;
  final int sequence;
  final String? partId;
}

final class ContinuityGoalCompletionTransition {
  const ContinuityGoalCompletionTransition({
    required this.transitionId,
    required this.goalId,
    required this.fromLifecycle,
    required this.toLifecycle,
    required this.goalRevision,
    required this.authorityKind,
    required this.evaluationRef,
    required this.notificationId,
  });

  factory ContinuityGoalCompletionTransition.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "transitionId",
      "goalId",
      "fromLifecycle",
      "toLifecycle",
      "goalRevision",
      "authorityKind",
      "evaluationRef",
      "notificationId",
    });
    return ContinuityGoalCompletionTransition(
      transitionId: _continuityString(json["transitionId"]),
      goalId: _continuityString(json["goalId"]),
      fromLifecycle: (() {
        final parsed = ContinuityGoalLifecycle.fromWire(json["fromLifecycle"]);
        if (parsed == ContinuityGoalLifecycle.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      toLifecycle: (() {
        final parsed = ContinuityGoalLifecycle.fromWire(json["toLifecycle"]);
        if (parsed == ContinuityGoalLifecycle.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      goalRevision: _continuityInt(json["goalRevision"]),
      authorityKind: (() {
        final parsed = ContinuityClosureAuthorityKind.fromWire(
          json["authorityKind"],
        );
        if (parsed == ContinuityClosureAuthorityKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      evaluationRef: ContinuitySourceRef.parse(json["evaluationRef"]),
      notificationId: _continuityString(json["notificationId"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["transitionId"] = transitionId;
    json["goalId"] = goalId;
    json["fromLifecycle"] = fromLifecycle.wireName;
    json["toLifecycle"] = toLifecycle.wireName;
    json["goalRevision"] = goalRevision;
    json["authorityKind"] = authorityKind.wireName;
    json["evaluationRef"] = evaluationRef.toJson();
    json["notificationId"] = notificationId;
    return json;
  }

  final String transitionId;
  final String goalId;
  final ContinuityGoalLifecycle fromLifecycle;
  final ContinuityGoalLifecycle toLifecycle;
  final int goalRevision;
  final ContinuityClosureAuthorityKind authorityKind;
  final ContinuitySourceRef evaluationRef;
  final String notificationId;
}

final class ContinuityParentGrantBasis {
  const ContinuityParentGrantBasis({
    required this.recipientConversationId,
    required this.recipientMembershipId,
    required this.revocationGeneration,
  });

  factory ContinuityParentGrantBasis.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "recipientConversationId",
      "recipientMembershipId",
      "revocationGeneration",
    });
    return ContinuityParentGrantBasis(
      recipientConversationId: _continuityString(
        json["recipientConversationId"],
      ),
      recipientMembershipId: _continuityString(json["recipientMembershipId"]),
      revocationGeneration: _continuityInt(json["revocationGeneration"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["recipientConversationId"] = recipientConversationId;
    json["recipientMembershipId"] = recipientMembershipId;
    json["revocationGeneration"] = revocationGeneration;
    return json;
  }

  final String recipientConversationId;
  final String recipientMembershipId;
  final int revocationGeneration;
}

final class ContinuityContextCompositionRequest {
  const ContinuityContextCompositionRequest({
    required this.conversationId,
    required this.recipientMembershipId,
    required this.authorizedScopes,
    required this.revocationGeneration,
    this.after,
    required this.limit,
  });

  factory ContinuityContextCompositionRequest.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "conversationId",
      "recipientMembershipId",
      "authorizedScopes",
      "revocationGeneration",
      "after",
      "limit",
    });
    return ContinuityContextCompositionRequest(
      conversationId: _continuityString(json["conversationId"]),
      recipientMembershipId: _continuityString(json["recipientMembershipId"]),
      authorizedScopes: _continuityList(json["authorizedScopes"])
          .map(
            (item) => (() {
              final parsed = ContinuityVisibilityScope.fromWire(item);
              if (parsed == ContinuityVisibilityScope.unrecognized) {
                throw const ContinuityContractException(
                  ContinuityFailureCode.invalidRequest,
                );
              }
              return parsed;
            })(),
          )
          .toList(growable: false),
      revocationGeneration: _continuityInt(json["revocationGeneration"]),
      after: json.containsKey("after") && json["after"] != null
          ? _continuityString(json["after"])
          : null,
      limit: _continuityInt(json["limit"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["conversationId"] = conversationId;
    json["recipientMembershipId"] = recipientMembershipId;
    json["authorizedScopes"] = authorizedScopes
        .map((item) => item.wireName)
        .toList(growable: false);
    json["revocationGeneration"] = revocationGeneration;
    if (after != null) {
      json["after"] = after!;
    }
    json["limit"] = limit;
    return json;
  }

  final String conversationId;
  final String recipientMembershipId;
  final List<ContinuityVisibilityScope> authorizedScopes;
  final int revocationGeneration;
  final String? after;
  final int limit;
}

final class ContinuityParentContextGrant {
  const ContinuityParentContextGrant({
    required this.grantId,
    required this.sourceConversationId,
    required this.recipientConversationId,
    required this.recipientMembershipId,
    required this.sourceRefs,
    required this.authorizedScopes,
    required this.status,
    required this.requestId,
    required this.revocationGeneration,
  });

  factory ContinuityParentContextGrant.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "grantId",
      "sourceConversationId",
      "recipientConversationId",
      "recipientMembershipId",
      "sourceRefs",
      "authorizedScopes",
      "status",
      "requestId",
      "revocationGeneration",
    });
    return ContinuityParentContextGrant(
      grantId: _continuityString(json["grantId"]),
      sourceConversationId: _continuityString(json["sourceConversationId"]),
      recipientConversationId: _continuityString(
        json["recipientConversationId"],
      ),
      recipientMembershipId: _continuityString(json["recipientMembershipId"]),
      sourceRefs: _continuityList(
        json["sourceRefs"],
      ).map((item) => ContinuitySourceRef.parse(item)).toList(growable: false),
      authorizedScopes: _continuityList(json["authorizedScopes"])
          .map(
            (item) => (() {
              final parsed = ContinuityVisibilityScope.fromWire(item);
              if (parsed == ContinuityVisibilityScope.unrecognized) {
                throw const ContinuityContractException(
                  ContinuityFailureCode.invalidRequest,
                );
              }
              return parsed;
            })(),
          )
          .toList(growable: false),
      status: (() {
        final parsed = ContinuityParentGrantStatus.fromWire(json["status"]);
        if (parsed == ContinuityParentGrantStatus.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      requestId: _continuityString(json["requestId"]),
      revocationGeneration: _continuityInt(json["revocationGeneration"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["grantId"] = grantId;
    json["sourceConversationId"] = sourceConversationId;
    json["recipientConversationId"] = recipientConversationId;
    json["recipientMembershipId"] = recipientMembershipId;
    json["sourceRefs"] = sourceRefs
        .map((item) => item.toJson())
        .toList(growable: false);
    json["authorizedScopes"] = authorizedScopes
        .map((item) => item.wireName)
        .toList(growable: false);
    json["status"] = status.wireName;
    json["requestId"] = requestId;
    json["revocationGeneration"] = revocationGeneration;
    return json;
  }

  final String grantId;
  final String sourceConversationId;
  final String recipientConversationId;
  final String recipientMembershipId;
  final List<ContinuitySourceRef> sourceRefs;
  final List<ContinuityVisibilityScope> authorizedScopes;
  final ContinuityParentGrantStatus status;
  final String requestId;
  final int revocationGeneration;
}

final class ContinuityTaskChildAdmission {
  const ContinuityTaskChildAdmission({
    required this.goalId,
    required this.parentConversationId,
    required this.speechAct,
    required this.followThroughKind,
    this.observedChildConversationId,
    this.observedCardAnchor,
    required this.requestId,
  });

  factory ContinuityTaskChildAdmission.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "goalId",
      "parentConversationId",
      "speechAct",
      "followThroughKind",
      "observedChildConversationId",
      "observedCardAnchor",
      "requestId",
    });
    return ContinuityTaskChildAdmission(
      goalId: _continuityString(json["goalId"]),
      parentConversationId: _continuityString(json["parentConversationId"]),
      speechAct: (() {
        final parsed = ContinuitySpeechAct.fromWire(json["speechAct"]);
        if (parsed == ContinuitySpeechAct.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      followThroughKind: (() {
        final parsed = ContinuityFollowThroughKind.fromWire(
          json["followThroughKind"],
        );
        if (parsed == ContinuityFollowThroughKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      observedChildConversationId:
          json.containsKey("observedChildConversationId") &&
              json["observedChildConversationId"] != null
          ? _continuityString(json["observedChildConversationId"])
          : null,
      observedCardAnchor:
          json.containsKey("observedCardAnchor") &&
              json["observedCardAnchor"] != null
          ? ContinuityParentCardAnchor.parse(json["observedCardAnchor"])
          : null,
      requestId: _continuityString(json["requestId"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["goalId"] = goalId;
    json["parentConversationId"] = parentConversationId;
    json["speechAct"] = speechAct.wireName;
    json["followThroughKind"] = followThroughKind.wireName;
    if (observedChildConversationId != null) {
      json["observedChildConversationId"] = observedChildConversationId!;
    }
    if (observedCardAnchor != null) {
      json["observedCardAnchor"] = observedCardAnchor!.toJson();
    }
    json["requestId"] = requestId;
    return json;
  }

  final String goalId;
  final String parentConversationId;
  final ContinuitySpeechAct speechAct;
  final ContinuityFollowThroughKind followThroughKind;
  final String? observedChildConversationId;
  final ContinuityParentCardAnchor? observedCardAnchor;
  final String requestId;
}

final class ContinuityTaskConversationRelation {
  const ContinuityTaskConversationRelation({
    required this.goalId,
    required this.parentConversationId,
    required this.childConversationId,
    required this.cardAnchor,
    required this.listingKind,
    required this.followThroughKind,
    this.completionTransition,
    required this.revision,
    required this.createdEvent,
  });

  factory ContinuityTaskConversationRelation.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "goalId",
      "parentConversationId",
      "childConversationId",
      "cardAnchor",
      "listingKind",
      "followThroughKind",
      "completionTransition",
      "revision",
      "createdEvent",
    });
    return ContinuityTaskConversationRelation(
      goalId: _continuityString(json["goalId"]),
      parentConversationId: _continuityString(json["parentConversationId"]),
      childConversationId: _continuityString(json["childConversationId"]),
      cardAnchor: ContinuityParentCardAnchor.parse(json["cardAnchor"]),
      listingKind: (() {
        final parsed = ContinuityTaskListingKind.fromWire(json["listingKind"]);
        if (parsed == ContinuityTaskListingKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      followThroughKind: (() {
        final parsed = ContinuityFollowThroughKind.fromWire(
          json["followThroughKind"],
        );
        if (parsed == ContinuityFollowThroughKind.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      completionTransition:
          json.containsKey("completionTransition") &&
              json["completionTransition"] != null
          ? ContinuityGoalCompletionTransition.parse(
              json["completionTransition"],
            )
          : null,
      revision: _continuityInt(json["revision"]),
      createdEvent: ContinuitySourceRef.parse(json["createdEvent"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["goalId"] = goalId;
    json["parentConversationId"] = parentConversationId;
    json["childConversationId"] = childConversationId;
    json["cardAnchor"] = cardAnchor.toJson();
    json["listingKind"] = listingKind.wireName;
    json["followThroughKind"] = followThroughKind.wireName;
    if (completionTransition != null) {
      json["completionTransition"] = completionTransition!.toJson();
    }
    json["revision"] = revision;
    json["createdEvent"] = createdEvent.toJson();
    return json;
  }

  final String goalId;
  final String parentConversationId;
  final String childConversationId;
  final ContinuityParentCardAnchor cardAnchor;
  final ContinuityTaskListingKind listingKind;
  final ContinuityFollowThroughKind followThroughKind;
  final ContinuityGoalCompletionTransition? completionTransition;
  final int revision;
  final ContinuitySourceRef createdEvent;
}

final class ContinuityQualificationRecord {
  const ContinuityQualificationRecord({
    required this.responsibilityId,
    required this.candidateIdentity,
    required this.datasetFamilySplit,
    required this.observationCount,
    required this.policyRevision,
    required this.result,
    this.expiresAt,
    required this.revoked,
  });

  factory ContinuityQualificationRecord.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "responsibilityId",
      "candidateIdentity",
      "datasetFamilySplit",
      "observationCount",
      "policyRevision",
      "result",
      "expiresAt",
      "revoked",
    });
    return ContinuityQualificationRecord(
      responsibilityId: _continuityString(json["responsibilityId"]),
      candidateIdentity: ContinuityCandidateIdentity.parse(
        json["candidateIdentity"],
      ),
      datasetFamilySplit: (() {
        final parsed = ContinuityDatasetSplit.fromWire(
          json["datasetFamilySplit"],
        );
        if (parsed == ContinuityDatasetSplit.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      observationCount: _continuityInt(json["observationCount"]),
      policyRevision: _continuityString(json["policyRevision"]),
      result: (() {
        final parsed = ContinuityQualificationResult.fromWire(json["result"]);
        if (parsed == ContinuityQualificationResult.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      expiresAt: json.containsKey("expiresAt") && json["expiresAt"] != null
          ? _continuityInt(json["expiresAt"])
          : null,
      revoked: _continuityBool(json["revoked"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["responsibilityId"] = responsibilityId;
    json["candidateIdentity"] = candidateIdentity.toJson();
    json["datasetFamilySplit"] = datasetFamilySplit.wireName;
    json["observationCount"] = observationCount;
    json["policyRevision"] = policyRevision;
    json["result"] = result.wireName;
    if (expiresAt != null) {
      json["expiresAt"] = expiresAt!;
    }
    json["revoked"] = revoked;
    return json;
  }

  final String responsibilityId;
  final ContinuityCandidateIdentity candidateIdentity;
  final ContinuityDatasetSplit datasetFamilySplit;
  final int observationCount;
  final String policyRevision;
  final ContinuityQualificationResult result;
  final int? expiresAt;
  final bool revoked;
}

final class ContinuityNativeCapabilitySnapshot {
  const ContinuityNativeCapabilitySnapshot({
    required this.exactResume,
    required this.fork,
    required this.compact,
    required this.steer,
    required this.cancel,
    required this.tools,
    required this.isolatedContext,
    required this.parallelContexts,
  });

  factory ContinuityNativeCapabilitySnapshot.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "exactResume",
      "fork",
      "compact",
      "steer",
      "cancel",
      "tools",
      "isolatedContext",
      "parallelContexts",
    });
    return ContinuityNativeCapabilitySnapshot(
      exactResume: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(
          json["exactResume"],
        );
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      fork: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(json["fork"]);
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      compact: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(json["compact"]);
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      steer: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(json["steer"]);
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      cancel: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(json["cancel"]);
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      tools: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(json["tools"]);
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      isolatedContext: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(
          json["isolatedContext"],
        );
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      parallelContexts: (() {
        final parsed = ContinuityCapabilitySupport.fromWire(
          json["parallelContexts"],
        );
        if (parsed == ContinuityCapabilitySupport.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["exactResume"] = exactResume.wireName;
    json["fork"] = fork.wireName;
    json["compact"] = compact.wireName;
    json["steer"] = steer.wireName;
    json["cancel"] = cancel.wireName;
    json["tools"] = tools.wireName;
    json["isolatedContext"] = isolatedContext.wireName;
    json["parallelContexts"] = parallelContexts.wireName;
    return json;
  }

  final ContinuityCapabilitySupport exactResume;
  final ContinuityCapabilitySupport fork;
  final ContinuityCapabilitySupport compact;
  final ContinuityCapabilitySupport steer;
  final ContinuityCapabilitySupport cancel;
  final ContinuityCapabilitySupport tools;
  final ContinuityCapabilitySupport isolatedContext;
  final ContinuityCapabilitySupport parallelContexts;
}

final class ContinuityFailure {
  const ContinuityFailure({
    required this.code,
    required this.stage,
    required this.recovery,
    required this.effectClass,
    required this.decisionLayer,
    required this.retryable,
  });

  factory ContinuityFailure.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    _continuityRejectUnknownKeys(json, const {
      "code",
      "stage",
      "recovery",
      "effectClass",
      "decisionLayer",
      "retryable",
    });
    return ContinuityFailure(
      code: (() {
        final parsed = ContinuityFailureCode.fromWire(json["code"]);
        if (parsed == ContinuityFailureCode.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      stage: (() {
        final parsed = ContinuityFailureStage.fromWire(json["stage"]);
        if (parsed == ContinuityFailureStage.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      recovery: (() {
        final parsed = ContinuityRecoveryClass.fromWire(json["recovery"]);
        if (parsed == ContinuityRecoveryClass.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      effectClass: (() {
        final parsed = ContinuityEffectClass.fromWire(json["effectClass"]);
        if (parsed == ContinuityEffectClass.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      decisionLayer: (() {
        final parsed = ContinuityDecisionLayer.fromWire(json["decisionLayer"]);
        if (parsed == ContinuityDecisionLayer.unrecognized) {
          throw const ContinuityContractException(
            ContinuityFailureCode.invalidRequest,
          );
        }
        return parsed;
      })(),
      retryable: _continuityBool(json["retryable"]),
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    json["code"] = code.wireName;
    json["stage"] = stage.wireName;
    json["recovery"] = recovery.wireName;
    json["effectClass"] = effectClass.wireName;
    json["decisionLayer"] = decisionLayer.wireName;
    json["retryable"] = retryable;
    return json;
  }

  final ContinuityFailureCode code;
  final ContinuityFailureStage stage;
  final ContinuityRecoveryClass recovery;
  final ContinuityEffectClass effectClass;
  final ContinuityDecisionLayer decisionLayer;
  final bool retryable;
}

sealed class ContinuityNextAttention {
  const ContinuityNextAttention();

  factory ContinuityNextAttention.parse(Object? value) {
    if (value is! Map) {
      throw const ContinuityContractException(
        ContinuityFailureCode.invalidRequest,
      );
    }
    final json = Map<Object?, Object?>.from(value);
    switch (json['kind']) {
      case "active-execution":
        return ContinuityNextAttentionActiveExecution.parse(json);
      case "dispatchable-step":
        return ContinuityNextAttentionDispatchableStep.parse(json);
      case "wait":
        return ContinuityNextAttentionWait.parse(json);
      default:
        throw const ContinuityContractException(
          ContinuityFailureCode.invalidRequest,
        );
    }
  }

  Map<String, Object?> toJson();
}

final class ContinuityNextAttentionActiveExecution
    extends ContinuityNextAttention {
  const ContinuityNextAttentionActiveExecution({required this.executionRef});

  factory ContinuityNextAttentionActiveExecution.parse(
    Map<Object?, Object?> json,
  ) {
    _continuityRejectUnknownKeys(json, const {"kind", "executionRef"});
    return ContinuityNextAttentionActiveExecution(
      executionRef: _continuityString(json["executionRef"]),
    );
  }

  @override
  Map<String, Object?> toJson() {
    final json = <String, Object?>{'kind': "active-execution"};
    json["executionRef"] = executionRef;
    return json;
  }

  final String executionRef;
}

final class ContinuityNextAttentionDispatchableStep
    extends ContinuityNextAttention {
  const ContinuityNextAttentionDispatchableStep({required this.stepRef});

  factory ContinuityNextAttentionDispatchableStep.parse(
    Map<Object?, Object?> json,
  ) {
    _continuityRejectUnknownKeys(json, const {"kind", "stepRef"});
    return ContinuityNextAttentionDispatchableStep(
      stepRef: _continuityString(json["stepRef"]),
    );
  }

  @override
  Map<String, Object?> toJson() {
    final json = <String, Object?>{'kind': "dispatchable-step"};
    json["stepRef"] = stepRef;
    return json;
  }

  final String stepRef;
}

final class ContinuityNextAttentionWait extends ContinuityNextAttention {
  const ContinuityNextAttentionWait({
    required this.triggerRef,
    required this.reviewPolicy,
    required this.responsibleParty,
    this.resumptionRef,
  });

  factory ContinuityNextAttentionWait.parse(Map<Object?, Object?> json) {
    _continuityRejectUnknownKeys(json, const {
      "kind",
      "triggerRef",
      "reviewPolicy",
      "responsibleParty",
      "resumptionRef",
    });
    return ContinuityNextAttentionWait(
      triggerRef: _continuityString(json["triggerRef"]),
      reviewPolicy: _continuityString(json["reviewPolicy"]),
      responsibleParty: _continuityString(json["responsibleParty"]),
      resumptionRef:
          json.containsKey("resumptionRef") && json["resumptionRef"] != null
          ? _continuityString(json["resumptionRef"])
          : null,
    );
  }

  @override
  Map<String, Object?> toJson() {
    final json = <String, Object?>{'kind': "wait"};
    json["triggerRef"] = triggerRef;
    json["reviewPolicy"] = reviewPolicy;
    json["responsibleParty"] = responsibleParty;
    if (resumptionRef != null) {
      json["resumptionRef"] = resumptionRef!;
    }
    return json;
  }

  final String triggerRef;
  final String reviewPolicy;
  final String responsibleParty;
  final String? resumptionRef;
}
