// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/widgets/tile.dart';

import 'route_aware_provider.dart';

/// Controls only the visibility of the existing software Back button.
enum MetroBackButtonVisibility {
  /// Follow the current route's ability to pop.
  auto,

  /// Show even on the root route. Use onWillPop to handle local state.
  show,

  /// Hide the button while retaining system Back handling.
  hide,
}

class _BodyBuilder extends StatefulWidget {
  const _BodyBuilder({
    required this.body,
    this.header,
    this.onWillPop,
    this.onDidPop,
    this.disableDefaultPopAnimation = false,
    required this.animatedPageKey,
    required this.backButtonAlignment,
    required this.backButtonVisibility,
    required this.softwareBackButtonRect,
  });

  final Widget body;
  final Widget? header;
  final Future<bool> Function()? onWillPop;
  final Future<void> Function()? onDidPop;
  final bool disableDefaultPopAnimation;
  final GlobalKey<MetroAnimatedPageState> animatedPageKey;
  final AlignmentGeometry backButtonAlignment;
  final MetroBackButtonVisibility backButtonVisibility;

  /// Optional bounds in page coordinates for a software Back button sharing
  /// a row with other controls. Overrides [backButtonAlignment] when supplied.
  final Rect? softwareBackButtonRect;

  @override
  State<_BodyBuilder> createState() => _BodyBuilderState();
}

class _BodyBuilderState extends State<_BodyBuilder> {
  bool _isTouch = false;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData metrics = MediaQuery.of(context);

    final double bottom = metrics.padding.bottom;
    final double top = metrics.padding.top;

    Widget content = widget.body;
    if (widget.header case final header?) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Expanded(child: widget.body),
        ],
      );
    }

    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    final bool canPop = route?.canPop ?? false;

    final visible = switch (widget.backButtonVisibility) {
      MetroBackButtonVisibility.auto => canPop,
      MetroBackButtonVisibility.show => true,
      MetroBackButtonVisibility.hide => false,
    };
    if (visible) {
      final bounds = widget.softwareBackButtonRect;
      final button = Tile(
        onTap: () {
          Navigator.maybePop(context);
        },
        onTouch: (isTouch) {
          setState(() {
            _isTouch = isTouch;
          });
        },
        child: Opacity(
          opacity: _isTouch ? 1.0 : 0.3,
          child: SizedBox(
            width: bounds?.width ?? 130,
            height: bounds?.height ?? 130,
            child: Center(
              child: SvgPicture.asset(
                'assets/ic_back.svg',
                semanticsLabel: 'Back',
                colorFilter: ColorFilter.mode(
                  Theme.of(context).colorScheme.onSurface,
                  BlendMode.srcIn,
                ),
                package: 'metro_ui',
              ),
            ),
          ),
        ),
      );
      content = Stack(
        fit: StackFit.loose,
        clipBehavior: Clip.none,
        children: [
          content,
          if (bounds != null)
            Positioned.fromRect(rect: bounds, child: button)
          else
            Align(
              alignment: widget.backButtonAlignment,
              child: Transform.translate(
                offset: const Offset(-35, -20),
                child: button,
              ),
            ),
        ],
      );
    }

    return MediaQuery(
      data: metrics.copyWith(
        padding: metrics.padding.copyWith(top: top, bottom: bottom),
      ),
      child: PopScope(
        canPop:
            !canPop &&
            widget.onWillPop == null &&
            !(MetroAppBarScope.maybeOf(context)?.isExpanded ?? false),
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) {
            return; // Pop 已发生，我们不做任何事
          }
          final appBar = MetroAppBarScope.controllerOf(context);
          if (appBar?.isExpanded ?? false) {
            appBar!.closeMenu();
            return;
          }
          // 拦截返回事件
          final bool shouldPop = widget.onWillPop != null
              ? await widget.onWillPop!()
              : true;
          if (shouldPop &&
              context.mounted &&
              route?.isCurrent == true &&
              route!.canPop) {
            MetroAppBarScope.controllerOf(context)?.beginNavigation(
              continuous: MetroSystemThemeData.of(context)
                  .continuousApplicationBar,
            );
            // 决定是否播放默认退出（didPop）动画
            final bool playDefault = !widget.disableDefaultPopAnimation;
            if (playDefault) {
              // 保留默认退出动画
              await widget.animatedPageKey.currentState?.didPop();
            }
            // 同时调用用户传入的自定义退出动画回调（若提供）
            if (widget.onDidPop != null) {
              //debugPrint('开始退出动画');
              await widget.onDidPop!();
            }

            // 动画完成后，手动退出页面
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          }
        },
        child: MetroAnimatedPage(key: widget.animatedPageKey, child: content),
      ),
    );
  }
}

/// 提供 Metro UI 风格的页面视觉布局结构。
///
/// 此类主要负责提供基础的页面结构与安全区域（SafeArea）处理，例如：
/// 自动处理并避让系统刘海、状态栏、以及当软键盘弹出时的底部收缩。
/// 这是构筑 Metro 风格应用的顶层容器级组件。
///
/// 另请参见：
///
///  * [MetroPageScaffoldState]，与此组件关联的状态类。
class MetroPageScaffold extends StatefulWidget {
  /// 创建 Metro Design 小部件的视觉脚手架。
  const MetroPageScaffold({
    super.key,
    this.body,
    this.header,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.primary = true,
    this.onWillPop,
    this.onDidPop,
    this.onDidPush,
    this.onDidPushNext,
    this.onDidPopNext,
    this.backButtonAlignment = Alignment.topLeft,
    this.backButtonVisibility = MetroBackButtonVisibility.auto,
    this.softwareBackButtonRect,
    this.useMaterialSurface = true,
    this.applicationBar,
    this.extendBodyToApplicationBar = true,
    this.enableZAxisEffect = false,
    this.disableDefaultPushAnimation = false,
    this.disableDefaultPopAnimation = false,
    this.disableDefaultPushNextAnimation = false,
    this.disableDefaultPopNextAnimation = false,
  });

  /// 返回按钮的对齐方式，当页面被推入导航栈具有上层页面时，会自动显示返回按钮。
  ///
  /// 默认显示在左上角 [Alignment.topLeft]。
  final AlignmentGeometry backButtonAlignment;

  /// Defaults to [MetroBackButtonVisibility.auto]. [onWillPop] handles Back independently.
  final MetroBackButtonVisibility backButtonVisibility;

  /// Optional bounds in page coordinates for a software Back button sharing
  /// a row with other controls. Overrides [backButtonAlignment] when supplied.
  final Rect? softwareBackButtonRect;

  /// Use a Material surface for descendants that require Ink painting.
  final bool useMaterialSurface;

  /// 整个页面的主要内容。
  ///
  /// 如果 [resizeToAvoidBottomInset] 为 false，
  /// 则当屏幕键盘出现时，主体内容不会在底部退缩调整大小以避开键盘。
  final Widget? body;

  /// Page header displayed above [body], typically a MetroPageHeader.
  final Widget? header;

  /// 页面框架最底层的背景颜色。
  final Color? backgroundColor;

  /// 如果为 true，页面主体当屏幕键盘出现时，将自动调整安全边距以避免被屏幕键盘等系统UI遮挡。
  ///
  /// 默认为 true。
  final bool? resizeToAvoidBottomInset;

  /// 是否将此页面的排版适配拓展至屏幕顶部边缘。
  ///
  /// 此属性默认值为 true。表明页面会自动计算并占据顶部系统状态栏（StatusBar）相应的留白与插槽。
  final bool primary;

  /// 当页面即将退出时调用，允许开发者执行自定义逻辑。
  /// 返回 true 表示允许退出，返回 false 表示阻止退出。
  final Future<bool> Function()? onWillPop;

  ///当路由发生时，会调用对于的方法，此处的方法建议不要产生任何业务逻辑而是纯粹的UI操作，否则会导致业务逻辑和UI耦合
  //当页面进入时调用
  final VoidCallback? onDidPush;
  //当页面退出时调用
  final Future<void> Function()? onDidPop;

  /// 当页面进入下一个页面时调用
  /// 设计目的是为了播放一段动画然后再进入下一个页面。不建议在这个方法中进行任何业务逻辑处理
  /// 你可以在[metroPagePush]中使用[dataToPass]参数传递泛型数据到此处
  /// 详细使用案例请参考demo
  final Future<void> Function<T>(T)? onDidPushNext;

  //当页面从下一个页面退出时调用
  final VoidCallback? onDidPopNext;

  /// Windows Phone 风格的底部 Application Bar 配置。
  ///
  /// 当页面成为顶层路由时，此菜单会自动显示并渐变淘入。
  /// 切换到其他页面时，该菜单会渐变消失，新页面的菜单在动画完成后显示。
  final MetroApplicationBar? applicationBar;

  /// 是否将 [body] 延伸到 Application Bar 下方。
  ///
  /// 默认值为 true，此时 [body] 的底部会被 Application Bar 覆盖。
  ///
  /// 设置为 false 后，当且仅当当前页面存在 Application Bar 时，
  /// 页面会自动在底部让出 Application Bar 折叠状态的高度（含底部安全区），
  /// 避免内容被遮挡。手动拖拽展开 Application Bar 时的高度不计算在内。
  final bool extendBodyToApplicationBar;

  /// 是否启用背景 Z 轴位移 + 半透明的推远效果。
  ///
  /// 启用后，[MetroContextMenu] 长按推远背景、或调用
  /// [MetroPageScaffoldState.pushBackBackground] 时，页面会沿 Z 轴向屏幕
  /// 深处平移并逐渐半透明（透出底色跟随主题背景）。
  ///
  /// 默认为 false（不启用）：页面保持普通 2D 布局，调用
  /// [MetroPageScaffoldState.pushBackBackground] 不会产生任何视觉变化。
  final bool enableZAxisEffect;

  /// 是否禁用默认的"进入（didPush）"翻页动画。
  ///
  /// 默认为 false：即使设置了 [onDidPush]，默认动画仍会播放，随后再调用
  /// [onDidPush] 回调。
  /// 设置为 true 时，将只播放 [onDidPush] 回调中的自定义动画（或直接完成），
  /// 不再播放默认的进入动画。
  final bool disableDefaultPushAnimation;

  /// 是否禁用默认的"退出（didPop）"翻页动画。
  ///
  /// 默认为 false：即使设置了 [onDidPop]，默认动画仍会播放，随后再调用
  /// [onDidPop] 回调。
  /// 设置为 true 时，将只播放 [onDidPop] 回调中的自定义动画（或直接退出），
  /// 不再播放默认的退出动画。
  final bool disableDefaultPopAnimation;

  /// 是否禁用默认的"跳转到下一页（didPushNext）"翻页动画。
  ///
  /// 默认为 false：即使设置了 [onDidPushNext]，默认动画仍会播放，随后再调用
  /// [onDidPushNext] 回调。
  /// 设置为 true 时，将只播放 [onDidPushNext] 回调中的自定义动画（或直接跳转），
  /// 不再播放默认的 pushNext 动画。
  final bool disableDefaultPushNextAnimation;

  /// 是否禁用默认的"从下一页返回（didPopNext）"翻页动画。
  ///
  /// 默认为 false：即使设置了 [onDidPopNext]，默认动画仍会播放，随后再调用
  /// [onDidPopNext] 回调。
  /// 设置为 true 时，将只播放 [onDidPopNext] 回调中的自定义动画（或直接完成），
  /// 不再播放默认的 popNext 动画。
  final bool disableDefaultPopNextAnimation;

  /// 从最接近的此类实例中查找 [MetroPageScaffoldState]。
  ///
  /// 如果没有此类实例包含给定的上下文，在调试模式下会导致断言，在发布模式下会抛出异常。
  ///
  /// 此方法可能会很耗时（它会遍历元素树）。
  ///
  /// {@tool dartpad}
  /// [MetroPageScaffold.of] 函数的典型用法是在 [MetroPageScaffold] 子小部件的 `build` 方法中调用它。
  ///
  /// ** 请参阅 examples/api/lib/material/scaffold/scaffold.of.0.dart 中的代码 **
  /// {@end-tool}
  ///
  /// {@tool dartpad}
  /// 当 [MetroPageScaffold] 实际上是在同一个 `build` 函数中创建时，`build` 函数的 `context` 参数不能用于查找 [MetroPageScaffold]（因为它在返回的小部件树中位于小部件的“上方”）。在这种情况下，可以使用以下技术与 [Builder] 提供一个新的作用域，其中包含“在”[MetroPageScaffold] 下的 [BuildContext]：
  ///
  /// ** 请参阅 examples/api/lib/material/scaffold/scaffold.of.1.dart 中的代码 **
  /// {@end-tool}
  ///
  /// 更有效的解决方案是将你的构建函数拆分为几个小部件。这会引入一个新的上下文，你可以从中获取 [MetroPageScaffold]。在这种解决方案中，你会有一个外部小部件来创建由新内部小部件实例填充的 [MetroPageScaffold]，然后在这些内部小部件中使用 [MetroPageScaffold.of]。
  ///
  /// 一个不太优雅但更快捷的解决方案是为 [MetroPageScaffold] 分配一个 [GlobalKey]，然后使用 `key.currentState` 属性来获取 [MetroPageScaffoldState]，而不是使用 [MetroPageScaffold.of] 函数。
  ///
  /// 如果范围内没有 [MetroPageScaffold]，则会抛出异常。要在没有 [MetroPageScaffold] 时返回 null，请使用 [maybeOf]。
  static MetroPageScaffoldState of(BuildContext context) {
    final MetroPageScaffoldState? result = context
        .findAncestorStateOfType<MetroPageScaffoldState>();
    if (result != null) {
      return result;
    }
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary(
        'Scaffold.of() called with a context that does not contain a Scaffold.',
      ),
      ErrorDescription(
        'No Scaffold ancestor could be found starting from the context that was passed to Scaffold.of(). '
        'This usually happens when the context provided is from the same StatefulWidget as that '
        'whose build function actually creates the Scaffold widget being sought.',
      ),
      ErrorHint(
        'There are several ways to avoid this problem. The simplest is to use a Builder to get a '
        'context that is "under" the Scaffold. For an example of this, please see the '
        'documentation for Scaffold.of():\n'
        '  https://api.flutter.dev/flutter/material/Scaffold/of.html',
      ),
      ErrorHint(
        'A more efficient solution is to split your build function into several widgets. This '
        'introduces a new context from which you can obtain the Scaffold. In this solution, '
        'you would have an outer widget that creates the Scaffold populated by instances of '
        'your new inner widgets, and then in these inner widgets you would use Scaffold.of().\n'
        'A less elegant but more expedient solution is assign a GlobalKey to the Scaffold, '
        'then use the key.currentState property to obtain the ScaffoldState rather than '
        'using the Scaffold.of() function.',
      ),
      context.describeElement('The context used was'),
    ]);
  }

  /// 从最接近的此类实例中查找 [MetroPageScaffoldState]。
  ///
  /// 如果没有此类实例包含给定的上下文，将返回 null。
  /// 要抛出异常，请使用 [of] 而不是此函数。
  ///
  /// 此方法可能会很耗时（它会遍历元素树）。
  ///
  /// 另请参见:
  ///
  ///  * [of]，这是一个类似的函数，但如果没有实例包含给定的上下文，它会抛出异常。其文档中还包括一些示例代码。
  static MetroPageScaffoldState? maybeOf(BuildContext context) {
    return context.findAncestorStateOfType<MetroPageScaffoldState>();
  }

  @override
  MetroPageScaffoldState createState() => MetroPageScaffoldState();
}

/// [MetroPageScaffold] 的状态。
///
/// 可以使用 [MetroPageScaffold.of] 从当前的 [BuildContext] 中获取 [MetroPageScaffoldState]。
class MetroPageScaffoldState extends State<MetroPageScaffold>
    with TickerProviderStateMixin, RouteAware {
  final GlobalKey _bodyKey = GlobalKey();
  bool _hasPanorama = false;

  // 用于控制 MetroAnimatedPage 的动画
  final GlobalKey<MetroAnimatedPageState> _metroAnimatedPageKey =
      GlobalKey<MetroAnimatedPageState>();

  // 背景 Z 轴空间动画控制器
  late AnimationController _zAxisController;
  late Animation<double> _zAxisAnimation;

  // 内部方法
  //late _ScaffoldGeometryNotifier _geometryNotifier;

  bool get _resizeToAvoidBottomInset {
    return widget.resizeToAvoidBottomInset ?? true;
  }

  /// 播放 MetroAnimatedPage 的默认退出动画。
  void prepareNavigation() {
    MetroAppBarScope.controllerOf(context)?.beginNavigation(
      continuous: MetroSystemThemeData.of(context).continuousApplicationBar,
    );
  }

  Future<void> playDefaultPushNextAnimation() async {
    await _metroAnimatedPageKey.currentState?.didPushNext();
  }

  /// Restore the page with its preset BackwardIn track.
  void playDefaultPopNextAnimation() {
    _metroAnimatedPageKey.currentState?.didPopNext();
  }

  /// 播放 MetroAnimatedPage 的默认进入动画。
  Future<void> playDefaultPushAnimation() async {
    await _metroAnimatedPageKey.currentState?.didPush();
  }

  /// 没有动画的时候的播放内容
  Future<void> playNonePushAnimation() async {
    await _metroAnimatedPageKey.currentState?.didFinish();
  }

  /// 触发背景向后推的动画，支持传递自定义动画曲线。
  /// [duration] 默认 500ms（也就是横线展开的时间）。
  ///
  /// 仅在 [MetroPageScaffold.enableZAxisEffect] 为 true 时生效，
  /// 否则该方法直接返回，不产生任何视觉变化。
  void pushBackBackground({
    Curve curve = Curves.linear,
    Duration duration = const Duration(milliseconds: 500),
  }) {
    if (!mounted || !widget.enableZAxisEffect) return;
    _zAxisController.duration = duration;
    _zAxisAnimation = CurvedAnimation(parent: _zAxisController, curve: curve);
    _zAxisController.forward();
  }

  /// 恢复原始层级
  ///
  /// 仅在 [MetroPageScaffold.enableZAxisEffect] 为 true 时生效，
  /// 否则该方法直接返回，不产生任何视觉变化。
  void restoreBackground({
    Curve curve = Curves.easeOutCubic,
    Duration duration = const Duration(milliseconds: 350),
  }) {
    if (!mounted || !widget.enableZAxisEffect) return;
    _zAxisController.duration = duration;
    // 使用 reverseCurve 保证倒退时的动画曲线也是平滑的
    _zAxisAnimation = CurvedAnimation(
      parent: _zAxisController,
      curve: Curves.linear,
      reverseCurve: curve,
    );
    _zAxisController.reverse();
  }

  @override
  void initState() {
    super.initState();

    // 初始化 Z 轴动画控制器（后推变暗动画）
    _zAxisController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _zAxisAnimation = CurvedAnimation(
      parent: _zAxisController,
      curve: Curves.easeOutCubic,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 登记当前页面的 Application Bar
      _updateApplicationBar();

      // 决定是否播放默认进入（didPush）动画
      final bool playDefault = !widget.disableDefaultPushAnimation;
      if (playDefault) {
        // 保留默认进入动画
        playDefaultPushAnimation();
      } else {
        // 已禁用默认进入动画：先把页面归位到最终（静止）状态
        playNonePushAnimation();
      }
      // 同时调用用户传入的自定义进入动画回调（若提供）
      widget.onDidPush?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 订阅路由变化
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didUpdateWidget(MetroPageScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.applicationBar != oldWidget.applicationBar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateApplicationBar();
      });
    }
  }

  @override
  void dispose() {
    //_geometryNotifier.dispose();
    _zAxisController.dispose();
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // @override
  // void didPush() {
  //   // 页面被推入，调用外部传入的回调
  //   //widget.onDidPush?.call();
  //   super.didPush();
  // }

  // @override
  // void didPop() {
  //   // 页面被弹出，调用外部传入的回调
  //   widget.onDidPop?.call();
  //   //super.didPop();
  // }

  // @override
  // void didPushNext() {
  //   // 新页面覆盖上来，调用外部传入的回调
  //   widget.onDidPushNext?.call(null);
  //   super.didPushNext();
  // }

  @override
  void didPopNext() {
    // 从下一页返回到本页，把本页的 Application Bar 重新显示
    _updateApplicationBar();

    // 决定是否播放默认 popNext（从下一页返回）动画
    final bool playDefault = !widget.disableDefaultPopNextAnimation;
    if (playDefault) {
      playDefaultPopNextAnimation();
    }
    // 同时调用用户传入的自定义回调（若提供）
    widget.onDidPopNext?.call();

    super.didPopNext();
  }

  /// 将当前页面的 Application Bar 注册到全局控制器。
  void _updateApplicationBar() {
    if (!mounted) return;
    MetroAppBarScope.controllerOf(context)
        ?.setAppBar(widget.applicationBar, owner: this);
  }

  /// Reserve the page's collapsed bar while the overlay switches ownership.
  double _applicationBarHeight(BuildContext context) {
    final bar = widget.applicationBar;
    if (bar == null || MetroAppBarScope.maybeOf(context) == null) return 0;
    return metroAppBarCollapsedHeight(bar) +
        MediaQuery.paddingOf(context).bottom;
  }

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasMediaQuery(context));
    assert(debugCheckHasDirectionality(context));
    final ThemeData themeData = Theme.of(context);
    final header = widget.header;

    Widget? body = widget.body == null && header == null
        ? null
        : NotificationListener<MetroPanoramaDetectNotification>(
            onNotification: (notification) {
              // 如果发现内部含有一个 Panorama！我们取消默认动画
              if (!_hasPanorama) {
                _hasPanorama = true;
                // 你可以在这里静默停止动画，或者将其重置
                _metroAnimatedPageKey.currentState?.didFinish(); // 停止推场动画
              }
              return true; // 拦截阻止冒泡
            },
            child: _BodyBuilder(
              body: KeyedSubtree(
                key: _bodyKey,
                child: widget.body ?? const SizedBox.shrink(),
              ),
              header: header,
              onWillPop: widget.onWillPop,
              onDidPop: widget.onDidPop,
              disableDefaultPopAnimation: widget.disableDefaultPopAnimation,
              animatedPageKey: _metroAnimatedPageKey,
              backButtonAlignment: widget.backButtonAlignment,
              backButtonVisibility: widget.backButtonVisibility,
              softwareBackButtonRect: widget.softwareBackButtonRect,
            ),
          );

    if (body != null) {
      MediaQueryData data = MediaQuery.of(context);
      // 如果 primary 为 false（不延展至顶部），才将顶部 padding 削减成0。
      // 否则保留其原始值，让内部的 SafeArea 能够读取到正缺的刘海高度以让出空间。
      if (!widget.primary) {
        data = data.removePadding(removeTop: true);
      }

      if (_resizeToAvoidBottomInset) {
        data = data.removeViewInsets(removeBottom: true);
      }
      body = MediaQuery(data: data, child: body);
    }

    // The minimum insets for contents of the Scaffold to keep visible.
    final EdgeInsets minInsets = MediaQuery.paddingOf(context).copyWith(
      bottom: _resizeToAvoidBottomInset
          ? MediaQuery.viewInsetsOf(context).bottom
          : 0.0,
    );

    // 底部需要让出的总高度：在键盘/系统 inset 的基础上，
    // 若要求不延伸至 Application Bar 下方且当前页面存在 Application Bar，
    // 则再加上其折叠高度（含底部安全区）。
    double bottomInset = math.max(0.0, minInsets.bottom);
    if (!widget.extendBodyToApplicationBar) {
      bottomInset += _applicationBarHeight(context);
    }

    final pageColor =
        widget.backgroundColor ?? themeData.scaffoldBackgroundColor;
    final insetBody = Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: body,
    );
    Widget scaffoldContent = widget.useMaterialSurface
        ? Material(color: pageColor, child: insetBody)
        : ColoredBox(color: pageColor, child: insetBody);

    // 仅在启用 Z 轴推远特性时，才包裹 3D 变换 + 半透明 + 背景垫层
    if (widget.enableZAxisEffect) {
      scaffoldContent = AnimatedBuilder(
        animation: _zAxisAnimation,
        builder: (context, child) {
          final double z = _zAxisAnimation.value * 200.0;
          final Matrix4 matrix = Matrix4.identity()
            //..setEntry(3, 2, 0.002) // perspective
            ..setEntry(2, 3, z)
            //解决该死的Flutter不认为这是个3D图形的问题，必须设置一个非常小的值来欺骗它，否则即使设置了Z轴偏移，Flutter也会认为它是个2D图形，导致z轴动画失效
            ..rotateX(z == 0 ? 0 : 0.000000000000001);

          // 页面被推远并半透明时，透出的底色必须与页面自身背景一致：
          // 页面之下（如桌面端 FlutterView 黑底 / Web 端浏览器白底）的原生底色
          // 与主题无关，会造成半透明背景色在不同平台上不一致。
          // 这里在 3D 变换层之下垫一层与页面背景同色的底，保证跟随主题、平台无关；
          // z=0（未推远）时页面完全不透明，该底色被完全遮挡，无任何影响。
          final Color pageBackground =
              widget.backgroundColor ?? themeData.scaffoldBackgroundColor;

          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: pageBackground),
              Transform(
                transform: matrix,
                alignment: FractionalOffset.center,
                child: Opacity(
                  opacity: 1.0 - (_zAxisAnimation.value * 0.4),
                  child: child,
                ),
              ),
            ],
          );
        },
        child: scaffoldContent,
      );
    }

    return ScrollNotificationObserver(child: scaffoldContent);
  }
}

// 用于特殊字组件通知父组件无需播放动画，直接完成页面切换
// 例如panorama页面自带了自己的动画，所以在进入panorama页面时不需要MetroPageScaffold再播放一段动画了
class MetroPanoramaDetectNotification extends Notification {
  const MetroPanoramaDetectNotification();
}
