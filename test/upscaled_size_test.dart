import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/services/player/upscaled_size.dart';

void main() {
  const phone = Size(2796, 1290);
  const upright = Size(1290, 726);

  Size? size(Size video, [Size shown = phone, BoxFit fit = BoxFit.contain]) =>
      upscaledSize(video: video, shown: shown, fit: fit);

  test('fills the height of the screen', () {
    expect(size(const Size(1280, 720)), const Size(2294, 1290));
    expect(size(const Size(1920, 1080)), const Size(2294, 1290));
    expect(size(const Size(854, 480)), const Size(2296, 1290));
  });

  test('fills the width when the video is wider than the screen', () {
    expect(size(const Size(1920, 800)), const Size(2796, 1164));
  });

  test('is centred on whole pixels', () {
    for (final video in const [
      Size(1280, 720),
      Size(1024, 576),
      Size(960, 720),
      Size(1920, 804),
    ]) {
      for (final fit in const [BoxFit.contain, BoxFit.cover]) {
        final drawn = size(video, phone, fit)!;
        expect((phone.width - drawn.width) % 2, 0);
        expect((phone.height - drawn.height) % 2, 0);
      }
    }
  });

  test('leaves a video alone that has enough pixels', () {
    expect(size(const Size(1920, 1080), upright), isNull);
    expect(size(const Size(1280, 720), upright), isNull);
    expect(size(const Size(3840, 2160)), isNull);
  });

  test('follows the way the video fills the screen', () {
    expect(size(const Size(1920, 1080), phone, BoxFit.cover),
        const Size(2796, 1572));
    expect(size(const Size(1920, 1080), phone, BoxFit.fill), phone);
  });

  test('stays within the memory of a phone', () {
    final drawn = size(const Size(1080, 1920), phone, BoxFit.cover)!;
    expect(drawn.width * drawn.height, lessThan(6600000));
  });

  test('waits for a size', () {
    expect(size(Size.zero), isNull);
    expect(size(const Size(1280, 720), Size.zero), isNull);
    expect(size(const Size(1280, 720), const Size(1290, double.infinity)),
        isNull);
  });
}
