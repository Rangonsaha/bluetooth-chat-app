import 'package:bluetooth_chat_app/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

/// Semantic color tokens for Air Chat, resolved per brightness.
class AirColors extends ThemeExtension<AirColors> {
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  final Color bubbleOutgoing;
  final Color bubbleOutgoingText;
  final Color bubbleOutgoingMeta;
  final Color bubbleIncoming;
  final Color bubbleIncomingText;
  final Color bubbleIncomingMeta;
  final Color readReceipt;

  final Color connected;
  final Color disconnected;
  final Color warning;
  final Color connectedSoft;
  final Color disconnectedSoft;
  final Color warningSoft;
  final Color primarySoft;

  const AirColors({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.bubbleOutgoing,
    required this.bubbleOutgoingText,
    required this.bubbleOutgoingMeta,
    required this.bubbleIncoming,
    required this.bubbleIncomingText,
    required this.bubbleIncomingMeta,
    required this.readReceipt,
    required this.connected,
    required this.disconnected,
    required this.warning,
    required this.connectedSoft,
    required this.disconnectedSoft,
    required this.warningSoft,
    required this.primarySoft,
  });

  static const light = AirColors(
    background: AppPalette.slate50,
    surface: AppPalette.white,
    surfaceMuted: AppPalette.slate100,
    border: AppPalette.slate200,
    textPrimary: AppPalette.slate900,
    textSecondary: AppPalette.slate500,
    textTertiary: AppPalette.slate400,
    bubbleOutgoing: AppPalette.primary,
    bubbleOutgoingText: AppPalette.white,
    bubbleOutgoingMeta: Color(0xCCFFFFFF),
    bubbleIncoming: AppPalette.white,
    bubbleIncomingText: AppPalette.slate900,
    bubbleIncomingMeta: AppPalette.slate400,
    readReceipt: Color(0xFFBAE6FD),
    connected: AppPalette.connected,
    disconnected: AppPalette.disconnected,
    warning: AppPalette.warning,
    connectedSoft: Color(0xFFDCFCE7),
    disconnectedSoft: Color(0xFFFEE2E2),
    warningSoft: Color(0xFFFEF3C7),
    primarySoft: Color(0xFFDBEAFE),
  );

  static const dark = AirColors(
    background: AppPalette.slate950,
    surface: AppPalette.slate900,
    surfaceMuted: AppPalette.slate800,
    border: AppPalette.slate800,
    textPrimary: AppPalette.slate50,
    textSecondary: AppPalette.slate400,
    textTertiary: AppPalette.slate500,
    bubbleOutgoing: AppPalette.primary,
    bubbleOutgoingText: AppPalette.white,
    bubbleOutgoingMeta: Color(0xCCFFFFFF),
    bubbleIncoming: AppPalette.slate800,
    bubbleIncomingText: AppPalette.slate50,
    bubbleIncomingMeta: AppPalette.slate400,
    readReceipt: Color(0xFFBAE6FD),
    connected: Color(0xFF22C55E),
    disconnected: Color(0xFFF87171),
    warning: Color(0xFFFBBF24),
    connectedSoft: Color(0x2622C55E),
    disconnectedSoft: Color(0x26F87171),
    warningSoft: Color(0x26FBBF24),
    primarySoft: Color(0x333B82F6),
  );

  @override
  AirColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? bubbleOutgoing,
    Color? bubbleOutgoingText,
    Color? bubbleOutgoingMeta,
    Color? bubbleIncoming,
    Color? bubbleIncomingText,
    Color? bubbleIncomingMeta,
    Color? readReceipt,
    Color? connected,
    Color? disconnected,
    Color? warning,
    Color? connectedSoft,
    Color? disconnectedSoft,
    Color? warningSoft,
    Color? primarySoft,
  }) {
    return AirColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      bubbleOutgoing: bubbleOutgoing ?? this.bubbleOutgoing,
      bubbleOutgoingText: bubbleOutgoingText ?? this.bubbleOutgoingText,
      bubbleOutgoingMeta: bubbleOutgoingMeta ?? this.bubbleOutgoingMeta,
      bubbleIncoming: bubbleIncoming ?? this.bubbleIncoming,
      bubbleIncomingText: bubbleIncomingText ?? this.bubbleIncomingText,
      bubbleIncomingMeta: bubbleIncomingMeta ?? this.bubbleIncomingMeta,
      readReceipt: readReceipt ?? this.readReceipt,
      connected: connected ?? this.connected,
      disconnected: disconnected ?? this.disconnected,
      warning: warning ?? this.warning,
      connectedSoft: connectedSoft ?? this.connectedSoft,
      disconnectedSoft: disconnectedSoft ?? this.disconnectedSoft,
      warningSoft: warningSoft ?? this.warningSoft,
      primarySoft: primarySoft ?? this.primarySoft,
    );
  }

  @override
  AirColors lerp(ThemeExtension<AirColors>? other, double t) {
    if (other is! AirColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AirColors(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      border: l(border, other.border),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textTertiary: l(textTertiary, other.textTertiary),
      bubbleOutgoing: l(bubbleOutgoing, other.bubbleOutgoing),
      bubbleOutgoingText: l(bubbleOutgoingText, other.bubbleOutgoingText),
      bubbleOutgoingMeta: l(bubbleOutgoingMeta, other.bubbleOutgoingMeta),
      bubbleIncoming: l(bubbleIncoming, other.bubbleIncoming),
      bubbleIncomingText: l(bubbleIncomingText, other.bubbleIncomingText),
      bubbleIncomingMeta: l(bubbleIncomingMeta, other.bubbleIncomingMeta),
      readReceipt: l(readReceipt, other.readReceipt),
      connected: l(connected, other.connected),
      disconnected: l(disconnected, other.disconnected),
      warning: l(warning, other.warning),
      connectedSoft: l(connectedSoft, other.connectedSoft),
      disconnectedSoft: l(disconnectedSoft, other.disconnectedSoft),
      warningSoft: l(warningSoft, other.warningSoft),
      primarySoft: l(primarySoft, other.primarySoft),
    );
  }
}

extension AirThemeContext on BuildContext {
  AirColors get air => Theme.of(this).extension<AirColors>() ?? AirColors.light;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}
