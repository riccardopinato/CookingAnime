import 'package:flutter/widgets.dart';

class AdaptiveBannerSlot extends StatelessWidget {
  const AdaptiveBannerSlot({super.key, required this.active});
  final bool active;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
