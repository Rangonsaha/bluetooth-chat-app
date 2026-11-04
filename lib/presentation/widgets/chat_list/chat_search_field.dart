import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

class ChatSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const ChatSearchField({super.key, required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.md),
      child: SizedBox(
        height: 42,
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: context.text.bodyMedium,
            decoration: InputDecoration(
              hintText: AppStrings.searchHint,
              contentPadding: EdgeInsets.zero,
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: air.textTertiary),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: air.textSecondary),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
