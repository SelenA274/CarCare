import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Durations and curves of every CarCare animation. All of them are short,
/// run once and never hold back an action: the new state is already in
/// place, and usable, while it fades in.
abstract final class AppMotion {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration theme = Duration(milliseconds: 300);

  /// Counting amounts, growing bars and drawing the trend line.
  static const Duration value = Duration(milliseconds: 400);

  /// Half a cycle of the loading placeholder.
  static const Duration pulse = Duration(milliseconds: 900);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve pop = Curves.easeOutBack;

  /// Whether the user asked for less motion: "Remove animations" on
  /// Android, "Reduce Motion" on iOS (NFR-07). Animations are then skipped,
  /// not shortened.
  static bool isReduced(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      (View.maybeOf(context)
              ?.platformDispatcher
              .accessibilityFeatures
              .reduceMotion ??
          false);

  /// [duration], or zero with reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      isReduced(context) ? Duration.zero : duration;
}

/// Light touch feedback. The device's own vibration setting decides whether
/// it is felt.
abstract final class AppHaptics {
  static void press() => HapticFeedback.lightImpact();
  static void select() => HapticFeedback.selectionClick();
  static void success() => HapticFeedback.mediumImpact();
}

/// The usual states of a screen's content, for [ContentFade.phase].
enum ContentPhase { loading, error, empty, content }

/// Fades [child] in whenever [phase] changes, for example from loading to
/// content.
///
/// The old content is replaced at once, never shown beside the new one, so
/// nothing is announced or tapped twice. The child stays usable and visible
/// to screen readers during the fade.
class ContentFade extends StatefulWidget {
  const ContentFade({
    super.key,
    required this.phase,
    required this.child,
    this.fadeOnFirstBuild = false,
  });

  final Object? phase;
  final Widget child;

  /// For content that appears on a screen already open, such as a message.
  final bool fadeOnFirstBuild;

  @override
  State<ContentFade> createState() => _ContentFadeState();
}

class _ContentFadeState extends State<ContentFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
    value: 1,
  );
  late final Animation<double> _opacity = _controller.drive(
    CurveTween(curve: AppMotion.enter),
  );
  bool _isFirstBuild = true;

  void _play() {
    if (AppMotion.isReduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isFirstBuild && widget.fadeOnFirstBuild) _play();
    _isFirstBuild = false;
  }

  @override
  void didUpdateWidget(ContentFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) _play();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    alwaysIncludeSemantics: true,
    child: widget.child,
  );
}

/// Shrinks a button slightly while it is pressed. The button reports the
/// press through the controller given to [builder], so scrolling and
/// disabled buttons behave as before.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.builder});

  final Widget Function(BuildContext context, WidgetStatesController states)
  builder;

  static const double pressedScale = 0.97;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  final WidgetStatesController _states = WidgetStatesController();
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.press,
  );
  late final Animation<double> _scale = _controller.drive(
    Tween<double>(
      begin: 1,
      end: PressScale.pressedScale,
    ).chain(CurveTween(curve: AppMotion.enter)),
  );
  bool _isPressed = false;
  bool _isReduced = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStates);
    // A quick tap still shows the whole press before the release.
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_isPressed) {
        _controller.reverse();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isReduced = AppMotion.isReduced(context);
  }

  void _onStates() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed == _isPressed) return;
    _isPressed = pressed;
    if (pressed) {
      if (!_isReduced) _controller.forward();
    } else if (_controller.isCompleted) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.builder(context, _states));
}

/// An [Image.frameBuilder] that fades a loaded image in. An image that is
/// already in memory appears at once.
Widget fadeInImageFrame(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) => wasSynchronouslyLoaded
    ? child
    : AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: AppMotion.of(context, AppMotion.standard),
        curve: AppMotion.enter,
        child: child,
      );
