enum PackageOperation {
  packageCatalog("package.catalog"),
  packageInstallPlan("package.install.plan"),
  packageInstallConfirm("package.install.confirm"),
  packageInstallApply("package.install.apply"),
  packageImport("package.import"),
  packageEnable("package.enable"),
  packageDisable("package.disable"),
  packageUninstallPreview("package.uninstall.preview"),
  packageUninstallDrain("package.uninstall.drain"),
  packageUninstallCollect("package.uninstall.collect"),
  packageRecover("package.recover"),
  packageUpdatePreview("package.update.preview"),
  packageUpdateApply("package.update.apply"),
  packageActivate("package.activate"),
  packageResourceSelect("package.resource.select"),
  unknown('');

  const PackageOperation(this.wireName);
  final String wireName;

  static PackageOperation fromWire(Object? value) {
    if (value is! String) return PackageOperation.unknown;
    for (final candidate in PackageOperation.values) {
      if (candidate != PackageOperation.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageOperation.unknown;
  }
}

enum PackageSourceKind {
  localImport("local-import"),
  localDirectory("local-directory"),
  officialDirectory("official-directory"),
  thirdPartyDirectory("third-party-directory"),
  unknown('');

  const PackageSourceKind(this.wireName);
  final String wireName;

  static PackageSourceKind fromWire(Object? value) {
    if (value is! String) return PackageSourceKind.unknown;
    for (final candidate in PackageSourceKind.values) {
      if (candidate != PackageSourceKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageSourceKind.unknown;
  }
}

enum PackageLifecycleKind {
  available("available"),
  downloaded("downloaded"),
  verified("verified"),
  localApproved("local-approved"),
  staged("staged"),
  installed("installed"),
  unknown('');

  const PackageLifecycleKind(this.wireName);
  final String wireName;

  static PackageLifecycleKind fromWire(Object? value) {
    if (value is! String) return PackageLifecycleKind.unknown;
    for (final candidate in PackageLifecycleKind.values) {
      if (candidate != PackageLifecycleKind.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageLifecycleKind.unknown;
  }
}

enum PackageInstanceLifecycle {
  discovered("discovered"),
  preparing("preparing"),
  active("active"),
  draining("draining"),
  stopped("stopped"),
  failed("failed"),
  quarantined("quarantined"),
  unknown('');

  const PackageInstanceLifecycle(this.wireName);
  final String wireName;

  static PackageInstanceLifecycle fromWire(Object? value) {
    if (value is! String) return PackageInstanceLifecycle.unknown;
    for (final candidate in PackageInstanceLifecycle.values) {
      if (candidate != PackageInstanceLifecycle.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageInstanceLifecycle.unknown;
  }
}

enum PackageRemainingWorkChoice {
  wait("wait"),
  cancel("cancel"),
  unknown('');

  const PackageRemainingWorkChoice(this.wireName);
  final String wireName;

  static PackageRemainingWorkChoice fromWire(Object? value) {
    if (value is! String) return PackageRemainingWorkChoice.unknown;
    for (final candidate in PackageRemainingWorkChoice.values) {
      if (candidate != PackageRemainingWorkChoice.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageRemainingWorkChoice.unknown;
  }
}

enum PackageRegistrationOwner {
  loginItem("login-item"),
  claudeCodeMcp("claude-code-mcp"),
  cursorMcp("cursor-mcp"),
  antigravityMcp("antigravity-mcp"),
  codexMcp("codex-mcp"),
  unknown('');

  const PackageRegistrationOwner(this.wireName);
  final String wireName;

  static PackageRegistrationOwner fromWire(Object? value) {
    if (value is! String) return PackageRegistrationOwner.unknown;
    for (final candidate in PackageRegistrationOwner.values) {
      if (candidate != PackageRegistrationOwner.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageRegistrationOwner.unknown;
  }
}

enum PackageMaintenanceOperation {
  updateApply("update-apply"),
  activation("activation"),
  unknown('');

  const PackageMaintenanceOperation(this.wireName);
  final String wireName;

  static PackageMaintenanceOperation fromWire(Object? value) {
    if (value is! String) return PackageMaintenanceOperation.unknown;
    for (final candidate in PackageMaintenanceOperation.values) {
      if (candidate != PackageMaintenanceOperation.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageMaintenanceOperation.unknown;
  }
}

enum PackagePreservedFact {
  history("history"),
  credentials("credentials"),
  protocolState("protocol-state"),
  unknown('');

  const PackagePreservedFact(this.wireName);
  final String wireName;

  static PackagePreservedFact fromWire(Object? value) {
    if (value is! String) return PackagePreservedFact.unknown;
    for (final candidate in PackagePreservedFact.values) {
      if (candidate != PackagePreservedFact.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackagePreservedFact.unknown;
  }
}

enum PackageFailureCode {
  packageArchiveUnavailable("package_archive_unavailable"),
  packageArchiveNotAFile("package_archive_not_a_file"),
  packageArchiveTooLarge("package_archive_too_large"),
  packageManifestMissing("package_manifest_missing"),
  packageManifestInvalid("package_manifest_invalid"),
  packageClientIncompatible("package_client_incompatible"),
  packageVersionAlreadyInstalled("package_version_already_installed"),
  packageNotInstalled("package_not_installed"),
  packageInstallPlanStale("package_install_plan_stale"),
  packageInstallConfirmationStale("package_install_confirmation_stale"),
  packageUninstallHasDependents("package_uninstall_has_dependents"),
  packageUninstallInFlight("package_uninstall_in_flight"),
  packageUninstallNotDrained("package_uninstall_not_drained"),
  packageInstanceStillActive("package_instance_still_active"),
  packageRegistrationInvalid("package_registration_invalid"),
  packageRegistrationReleaseInputsMissing(
    "package_registration_release_inputs_missing",
  ),
  packageRegistrationApprovalStale("package_registration_approval_stale"),
  packageRegistrationReleaseFailed("package_registration_release_failed"),
  packageRegistrationOwnerUnavailable("package_registration_owner_unavailable"),
  packageMaintenanceDecisionUnreadable(
    "package_maintenance_decision_unreadable",
  ),
  packageMaintenanceWorkInFlight("package_maintenance_work_in_flight"),
  packageMaintenanceAdmissionClosed("package_maintenance_admission_closed"),
  unknown('');

  const PackageFailureCode(this.wireName);
  final String wireName;

  static PackageFailureCode fromWire(Object? value) {
    if (value is! String) return PackageFailureCode.unknown;
    for (final candidate in PackageFailureCode.values) {
      if (candidate != PackageFailureCode.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return PackageFailureCode.unknown;
  }
}

const String packageBridgeSchemaVersion = 'licoup.package-lifecycle.bridge.v1';
const int packageBridgeMaxRequestBytes = 1048576;
const int packageBridgeMaxArchiveBytes = 268435456;
const int packageBridgeMaxRegistrations = 32;
const int packageBridgeMaxInstances = 64;
