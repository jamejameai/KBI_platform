import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';

/// Subscription plans. Beta: owner can switch plans locally to unlock and
/// test plan-gated features such as the AI Product Photo Assistant.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final currentPlan = store.settings.plan;
    final plans = s.planList;

    return LargeTitleScaffold(
      title: s.plans,
      subtitle: s.plansBeta,
      children: [
        for (final (plan, name, price, features) in plans) ...[
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(name, style: tt.titleLarge)),
                    if (plan == currentPlan)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AngkorTheme.dark,
                          borderRadius:
                              BorderRadius.circular(AngkorTheme.radiusSmall),
                        ),
                        child: Text(
                          s.currentPlan,
                          style: tt.labelMedium
                              ?.copyWith(color: AngkorTheme.white),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: price, style: tt.displaySmall),
                      TextSpan(text: ' ${s.perMonth}', style: tt.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final f in features)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.check,
                          size: 20,
                          color: AngkorTheme.dark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(f, style: tt.bodyLarge)),
                      ],
                    ),
                  ),
                if (plan != currentPlan) ...[
                  const SizedBox(height: 16),
                  OutlinedButton(
                    key: ValueKey('activate_plan_${plan.name}'),
                    onPressed: () {
                      context.storeRead.updateSettings(plan: plan);
                      showSnack(context, s.planActivated(name));
                    },
                    child: Text(s.activatePlan),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
