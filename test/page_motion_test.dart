import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/page_motion.dart';

const _screen = Size(400, 800);
const _cardKey = ValueKey('card');
const _pictureKey = ValueKey('picture');

/// How often the lower page was built.
int _builds = 0;

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    _builds++;
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            left: 40,
            top: 300,
            width: 100,
            height: 150,
            child: Builder(
              builder: (context) => GestureDetector(
                onTap: () =>
                    ZoomCard.open(context, () => context.pushNamed('/show')),
                onLongPress: () =>
                    ZoomCard.open(context, () => context.pushNamed('/story')),
                child: const ZoomCard(
                  key: _cardKey,
                  radius: 12,
                  child: ColoredBox(color: Colors.red, child: Text('face')),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: TextButton(
              onPressed: () => context.pushNamed('/plain'),
              child: const Text('plain'),
            ),
          ),
          for (final (name, x) in [('story', -0.6), ('notes', 0.6)])
            Align(
              alignment: Alignment(x, 1),
              child: TextButton(
                onPressed: () => context.pushNamed('/$name'),
                child: Text(name),
              ),
            ),
        ],
      ),
    );
  }
}

/// Can be pulled down to go back.
class _Story extends StatelessWidget {
  const _Story();

  @override
  Widget build(BuildContext context) => PullToClose(
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 500,
                child: ZoomPicture(
                  builder: (_, size, _) => SizedBox.fromSize(
                    key: _pictureKey,
                    size: size,
                    child: const ColoredBox(color: Colors.red),
                  ),
                ),
              ),
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < 20; i++)
                      SizedBox(width: 100, child: Text('cell $i')),
                  ],
                ),
              ),
              for (var i = 0; i < 30; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: SizedBox(height: 60, child: Text('row $i')),
                ),
            ],
          ),
        ),
      );
}

/// Two lists under one header, as on a title's page.
class _Tabs extends StatelessWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context) => PullToClose(
        child: DefaultTabController(
          length: 2,
          child: Scaffold(
            body: NestedScrollView(
              physics: const BouncingScrollPhysics(),
              headerSliverBuilder: (context, _) => [
                SliverOverlapAbsorber(
                  handle:
                      NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                  sliver: const SliverAppBar(
                    pinned: true,
                    expandedHeight: 300,
                    automaticallyImplyLeading: false,
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  for (final name in ['first', 'second'])
                    Builder(
                      builder: (context) => CustomScrollView(
                        key: PageStorageKey(name),
                        slivers: [
                          SliverOverlapInjector(
                            handle: NestedScrollView
                                .sliverOverlapAbsorberHandleFor(context),
                          ),
                          SliverList.builder(
                            itemCount: 40,
                            itemBuilder: (_, i) => SizedBox(
                                height: 60, child: Text('$name $i')),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Show extends StatelessWidget {
  const _Show();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 500,
              child: ZoomPicture(
                builder: (_, size, _) => SizedBox.fromSize(
                  key: _pictureKey,
                  size: size,
                  child: const ColoredBox(color: Colors.red),
                ),
              ),
            ),
            FadeTransition(
              opacity: ZoomCard.openedOf(context),
              child: TextButton(
                onPressed: () => context.maybePop(),
                child: const Text('back'),
              ),
            ),
          ],
        ),
      );
}

final _module = createModule(
  register: (c) => c
    ..route('/',
        transition: PageMotion.fade, child: (_, _) => const _Home())
    ..route('/show', child: (_, _) => const _Show())
    ..route('/story', child: (_, _) => const _Story())
    ..route('/tabs', child: (_, _) => const _Tabs())
    ..route('/notes',
        transition: PageMotion.fade, child: (_, _) => const _Story())
    ..route('/plain',
        child: (_, _) => const Scaffold(
              body: EdgeBlur(
                bottom: 60,
                child: SizedBox.expand(child: Text('plain page')),
              ),
            )),
);

Future<void> _start(WidgetTester tester, {bool still = false}) async {
  tester.view
    ..physicalSize = _screen
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _builds = 0;
  await tester.pumpWidget(ModularApp(
    module: _module,
    defaultTransition: PageMotion.push,
    child: Builder(
      builder: (context) => MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(disableAnimations: still),
        child: MaterialApp.router(
          routerConfig: ModularApp.routerConfigOf(context),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// The first two frames build the page and start the clock.
Future<void> _begin(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

double _opacityOf(WidgetTester tester, Finder finder) => tester
    .widget<Opacity>(
        find.descendant(of: finder, matching: find.byType(Opacity)).first)
    .opacity;

void main() {
  const place = Rect.fromLTWH(40, 300, 100, 150);

  testWidgets('a page grows out of the card and shrinks back into it',
      (tester) async {
    await _start(tester);
    await tester.tap(find.byKey(_cardKey));
    await _begin(tester);
    // Barely under way: the picture still covers the card.
    var picture = tester.getRect(find.byKey(_pictureKey));
    expect(picture.left, closeTo(place.left, 4));
    expect(picture.width, closeTo(place.width, 14));
    expect(picture.width / picture.height, closeTo(100 / 150, 0.01));
    expect(find.text('face'), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 80));
    picture = tester.getRect(find.byKey(_pictureKey));
    expect(picture.width, inExclusiveRange(200, 320));
    expect(_opacityOf(tester, find.byKey(_cardKey)), 0);

    await tester.pump(const Duration(milliseconds: 520));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.getRect(find.byKey(_pictureKey)),
        const Rect.fromLTWH(0, 0, 400, 500));
    // Only the hidden page below still has it.
    expect(find.text('face'), findsNothing);
    expect(find.text('face', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('back'));
    await _begin(tester);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getRect(find.byKey(_pictureKey)).left, closeTo(place.left, 6));
    expect(_opacityOf(tester, find.byKey(_cardKey)), 0);
    await tester.pumpAndSettle();
    expect(find.byKey(_pictureKey), findsNothing);
    expect(_opacityOf(tester, find.byKey(_cardKey)), 1);
    expect(tester.getRect(find.byKey(_cardKey)), place);
  });

  testWidgets('the page below is not rebuilt', (tester) async {
    await _start(tester);
    final before = _builds;
    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('plain'));
    await tester.pumpAndSettle();
    expect(_builds, before);
  });

  testWidgets('without a card a page slides in and pushes the other aside',
      (tester) async {
    await _start(tester);
    await tester.tap(find.text('plain'));
    await _begin(tester);
    await tester.pump(const Duration(milliseconds: 80));
    final left = tester.getTopLeft(find.text('plain page')).dx;
    expect(left, inExclusiveRange(40, 300));
    expect(tester.getRect(find.byKey(_cardKey)).left,
        closeTo(place.left - 0.3 * (400 - left), 1));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('plain page')).dx, 0);
  });

  testWidgets('a swipe from the edge carries the page back to its card',
      (tester) async {
    await _start(tester);
    await tester.tap(find.byKey(_cardKey));
    await tester.pumpAndSettle();

    // Let go early: it springs back.
    var finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(25, 0));
    await finger.moveBy(const Offset(40, 20));
    await tester.pump();
    final held = tester.getRect(find.byKey(_pictureKey));
    expect(held.width, lessThan(400));
    expect(held.left, greaterThan(20));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_pictureKey)),
        const Rect.fromLTWH(0, 0, 400, 500));

    // Far enough: it goes back.
    finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(25, 0));
    await finger.moveBy(const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_pictureKey), findsNothing);
    expect(_opacityOf(tester, find.byKey(_cardKey)), 1);
  });

  testWidgets('a swipe slides a page without a card away', (tester) async {
    await _start(tester);
    await tester.tap(find.text('plain'));
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(25, 0));
    await finger.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('plain page')).dx, closeTo(125, 1));
    await finger.moveBy(const Offset(150, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('plain page'), findsNothing);
  });

  group('pulled down', () {
    const whole = Rect.fromLTWH(0, 0, 400, 500);
    final picture = find.byKey(_pictureKey);

    Future<void> open(WidgetTester tester) async {
      await _start(tester);
      await tester.longPress(find.byKey(_cardKey));
      await tester.pumpAndSettle();
      expect(tester.getRect(picture), whole);
    }

    /// The list's own place, whatever the page is doing.
    double scrolled(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;

    testWidgets('a page stays under the finger and goes back to its card',
        (tester) async {
      await open(tester);
      // Let go early: it springs back.
      var finger = await tester.startGesture(const Offset(200, 200));
      await finger.moveBy(const Offset(0, 12));
      await finger.moveBy(const Offset(10, 80));
      await tester.pump();
      final held = tester.getRect(picture);
      expect(held.width, inExclusiveRange(330, 390));
      expect(held.top, greaterThan(20));
      // The point it was taken by is still the one under the finger.
      final taken = Offset(
          held.left + 200 / 400 * held.width, held.top + 212 / 500 * held.height);
      expect(taken.dx, closeTo(210, 1));
      expect(taken.dy, closeTo(292, 1));
      expect(scrolled(tester), 0);
      expect(find.byKey(_cardKey), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(picture), whole);

      // Far enough: it goes back.
      finger = await tester.startGesture(const Offset(200, 200));
      await finger.moveBy(const Offset(0, 12));
      await finger.moveBy(const Offset(0, 200));
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(picture, findsNothing);
      expect(_opacityOf(tester, find.byKey(_cardKey)), 1);
    });

    testWidgets('a quick flick is enough', (tester) async {
      await open(tester);
      // So quick that its first movement would do for the list as well.
      await tester.flingFrom(
          const Offset(200, 200), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(picture, findsNothing);
    });

    testWidgets('only from the top of what is under the finger',
        (tester) async {
      await open(tester);
      await tester.dragFrom(const Offset(200, 400), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(scrolled(tester), closeTo(100, 20));
      final there = scrolled(tester);

      final finger = await tester.startGesture(const Offset(200, 300));
      await finger.moveBy(const Offset(0, 30));
      await finger.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(tester.getRect(picture).width, 400);
      expect(scrolled(tester), lessThan(there));
      await finger.up();
      await tester.pumpAndSettle();
      expect(picture, findsOneWidget);
    });

    testWidgets('not between the rows of a list further down either',
        (tester) async {
      await open(tester);
      await tester.dragFrom(const Offset(200, 700), const Offset(0, -500));
      await tester.pumpAndSettle();
      final before = scrolled(tester);
      expect(before, greaterThan(300));
      // The rows end before this.
      await tester.dragFrom(const Offset(390, 300), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(picture, findsOneWidget);
      expect(scrolled(tester), lessThan(before - 200));
    });

    testWidgets('not while the list still moves towards its top',
        (tester) async {
      await open(tester);
      await tester.dragFrom(const Offset(200, 700), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.flingFrom(
          const Offset(200, 200), const Offset(0, 100), 3000);
      for (var i = 0; i < 60 && scrolled(tester) > 0; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scrolled(tester), lessThanOrEqualTo(0));
      await tester.flingFrom(
          const Offset(200, 200), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(tester.getRect(picture), whole);
    });

    testWidgets('and leaves every other movement alone', (tester) async {
      await open(tester);
      await tester.dragFrom(const Offset(300, 550), const Offset(-150, 40));
      await tester.pumpAndSettle();
      expect(tester.getRect(picture), whole);
      expect(find.text('cell 0'), findsNothing);

      await tester.dragFrom(const Offset(200, 400), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(scrolled(tester), greaterThan(150));
    });

    testWidgets('a page without a card slides down', (tester) async {
      for (final name in ['story', 'notes']) {
        await _start(tester);
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        final finger = await tester.startGesture(const Offset(200, 200));
        await finger.moveBy(const Offset(0, 12));
        await finger.moveBy(const Offset(0, 100));
        await tester.pump();
        expect(tester.getRect(picture), whole.shift(const Offset(0, 100)));
        // What it lay on stays where it is.
        expect(tester.getRect(find.byKey(_cardKey)), place);
        await finger.moveBy(const Offset(0, 100));
        await tester.pump(const Duration(milliseconds: 300));
        await finger.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.getRect(picture).left, 0);
        expect(tester.getRect(picture).top, greaterThan(200));
        await tester.pumpAndSettle();
        expect(picture, findsNothing);
        expect(tester.getRect(find.byKey(_cardKey)), place);
      }
    });

    testWidgets('a page of tabs first scrolls all the way back',
        (tester) async {
      await _start(tester);
      unawaited(tester
          .element(find.byKey(_cardKey))
          .pushNamed('/tabs'));
      await tester.pumpAndSettle();
      Future<void> pull(double by) async {
        final finger = await tester.startGesture(const Offset(200, 420));
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(0, by / 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 300));
        await finger.up();
        await tester.pumpAndSettle();
      }

      // The header is gone and the list itself has moved as well.
      await pull(-400);
      expect(find.text('first 0').hitTestable(), findsNothing);
      await pull(300);
      expect(find.byType(_Tabs), findsOneWidget);
      await pull(300);
      expect(find.byType(_Tabs), findsOneWidget);
      expect(tester.getTopLeft(find.text('first 0')).dy, 300);
      await pull(300);
      expect(find.byType(_Tabs), findsNothing);
    });

    testWidgets('not while the keyboard is up', (tester) async {
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await open(tester);
      await tester.dragFrom(const Offset(200, 200), const Offset(0, 250));
      await tester.pumpAndSettle();
      expect(tester.getRect(picture), whole);
    });
  });

  testWidgets('the soft edges of a page keep its corners while it moves',
      (tester) async {
    tester.view.viewPadding = const FakeViewPadding(top: 59);
    await _start(tester);
    await tester.tap(find.text('plain'));
    await tester.pumpAndSettle();
    ClipRRect cut() => tester.widget(find.descendant(
        of: find.byType(EdgeBlur), matching: find.byType(ClipRRect)));
    expect(cut().clipBehavior, Clip.none);

    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(25, 0));
    await finger.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(cut().clipBehavior, Clip.antiAlias);
    expect(cut().clipper!.getClip(_screen),
        RRect.fromLTRBR(0, 0, 400, 800, const Radius.circular(55)));

    await finger.moveBy(const Offset(-100, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(cut().clipBehavior, Clip.none);
  });

  testWidgets('going back at once turns the page around', (tester) async {
    await _start(tester);
    await tester.tap(find.byKey(_cardKey));
    await _begin(tester);
    await tester.pump(const Duration(milliseconds: 80));
    final there = tester.getRect(find.byKey(_pictureKey));
    tester.element(find.byKey(_pictureKey)).maybePop();
    await tester.pump();
    final turned = tester.getRect(find.byKey(_pictureKey));
    expect(turned.width, closeTo(there.width, 1));
    await tester.pumpAndSettle();
    expect(find.byKey(_pictureKey), findsNothing);
    expect(_opacityOf(tester, find.byKey(_cardKey)), 1);
  });

  testWidgets('Reduce Motion fades instead', (tester) async {
    await _start(tester, still: true);
    await tester.tap(find.byKey(_cardKey));
    await _begin(tester);
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getRect(find.byKey(_pictureKey)),
        const Rect.fromLTWH(0, 0, 400, 500));
    expect(find.text('face'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.byKey(_pictureKey), findsNothing);
  });
}
