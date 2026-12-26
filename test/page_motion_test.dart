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
        ],
      ),
    );
  }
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
