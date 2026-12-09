import 'package:licoup/src/frontend/l10n/lico_strings.dart';

String formatAgentUsageTimeLabel(DateTime time) {
  return '${time.month}-${time.day}';
}

String formatAgentUsageTooltipNumber(num value) {
  if (value <= 0) {
    return '0';
  }
  return formatAgentUsageNumber(value);
}

String formatAgentUsageNumber(num value) {
  if (value <= 0) {
    return '0';
  }
  if (value >= 1000000000000) {
    return '${_compactScaled(value / 1000000000000)}T';
  }
  if (value >= 1000000000) {
    return '${_compactScaled(value / 1000000000)}B';
  }
  if (value >= 1000000) {
    return '${_compactScaled(value / 1000000)}M';
  }
  if (value >= 1000) {
    return '${_compactScaled(value / 1000)}K';
  }
  final normalized = value is int || value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return _withThousandsSeparators(normalized);
}

String formatCompactAgentUsageNumber(num value) {
  return formatAgentUsageNumber(value);
}

String _compactScaled(num scaled) {
  if (scaled >= 100) {
    return scaled.round().toString();
  }
  return _trimTrailingZero(scaled.toStringAsFixed(1));
}

String _trimTrailingZero(String value) {
  if (value.endsWith('.0')) {
    return value.substring(0, value.length - 2);
  }
  return value;
}

String _withThousandsSeparators(String value) {
  final parts = value.split('.');
  final text = parts.first;
  final buffer = StringBuffer();
  for (var index = 0; index < text.length; index += 1) {
    if (index > 0 && (text.length - index) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(text[index]);
  }
  if (parts.length > 1 && parts[1].isNotEmpty) {
    buffer.write('.');
    buffer.write(parts[1]);
  }
  return buffer.toString();
}

String formatAgentUsagePercent(num value, num total) {
  if (value <= 0 || total <= 0) {
    return '0%';
  }
  return '${((value / total) * 100).clamp(0, 999).round()}%';
}

/// Bar fill width as this row's share of the section total (not max among rows).
double agentUsageShareFraction(num value, num total) {
  if (value <= 0 || total <= 0) {
    return 0;
  }
  return (value / total).clamp(0.0, 1.0).toDouble();
}

String agentUsageWarningLabel(String value, LicoStrings strings) {
  return switch (value.trim().toLowerCase()) {
    'codex_local_token_event_scan_failed' =>
      strings.isChinese
          ? 'ChatGPT Token 历史扫描失败'
          : 'ChatGPT token history scan failed',
    'native_history_scan_failed' =>
      strings.isChinese ? '原生历史扫描失败' : 'Native history scan failed',
    'native_usage_source_read_failed' =>
      strings.isChinese
          ? '无法读取 Agent 历史用量'
          : 'Unable to read Agent usage history',
    'native_usage_source_migration_incomplete' =>
      strings.isChinese
          ? '部分历史用量无法核实，已保留原有用量'
          : 'Some historical usage could not be verified; prior usage totals are preserved',
    'native_usage_cache_schema_unsupported' =>
      strings.isChinese
          ? '用量缓存版本不受支持，已保留原有数据'
          : 'Usage cache version is unsupported; existing data is preserved',
    'target_scan_failed' =>
      strings.isChinese ? '智能体检测失败' : 'Agent detection failed',
    // Hosted Cursor ledger. The session codes mean the local Cursor sign-in
    // could not be used, never that usage was invented.
    'cursor_usage_request_failed' =>
      strings.isChinese ? 'Cursor 用量接口请求失败' : 'Cursor usage request failed',
    'cursor_usage_unauthorized' =>
      strings.isChinese ? 'Cursor 会话已被拒绝' : 'Cursor session rejected',
    'cursor_usage_response_invalid' =>
      strings.isChinese ? 'Cursor 用量响应无效' : 'Cursor usage response invalid',
    'cursor_usage_response_too_large' =>
      strings.isChinese ? 'Cursor 用量响应过大' : 'Cursor usage response too large',
    'cursor_usage_pagination_incomplete' =>
      strings.isChinese
          ? 'Cursor 用量分页不完整，已放弃本次统计'
          : 'Cursor usage paging incomplete; totals withheld',
    'cursor_usage_timeout' =>
      strings.isChinese ? 'Cursor 用量拉取超时' : 'Cursor usage fetch timed out',
    'cursor_auth_token_absent' =>
      strings.isChinese ? 'Cursor 未登录' : 'Cursor not signed in',
    'cursor_auth_token_expired' =>
      strings.isChinese ? 'Cursor 登录已过期' : 'Cursor session expired',
    'cursor_auth_token_unreadable' || 'cursor_state_store_unavailable' =>
      strings.isChinese
          ? '无法读取 Cursor 本地会话'
          : 'Cursor local session unreadable',
    'cursor_auth_session_underivable' =>
      strings.isChinese ? 'Cursor 会话凭据无效' : 'Cursor session credential invalid',
    _ => strings.isChinese ? '用量统计存在未识别警告' : 'Unrecognized usage warning',
  };
}

/// Internal scan-skip noise that must never surface as a user-facing warning.
bool agentUsageWarningIsInternalNoise(String value) {
  final code = value.trim().toLowerCase();
  return code.startsWith('excluded_') ||
      code == 'symlink_not_followed' ||
      code == 'openclaw_gateway_usage_query_failed' ||
      code == 'unsupported_file_type' ||
      code == 'native_usage_cache_failed' ||
      code == 'native_usage_source_read_failed' ||
      code.startsWith('cursor_');
}
