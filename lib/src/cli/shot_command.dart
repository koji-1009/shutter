import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;

import '../api/shoot.dart';
import '../context.dart';
import '../numbers.dart';
import '../reporters/shot_reporter.dart';
import '../run/setup.dart';
import 'io_sinks.dart';
import 'shot_options.dart';

/// The setup of a run given no options, whose values the options default
/// to.
const _plain = ShotSetup();

/// `shutter shot` — renders the previews of the named files, or one
/// `--widget`, into a new run. With [semantics], `shutter semantics`:
/// the same shots, drawn as their semantics tree.
class ShotCommand(final ShutterContext context, {final bool semantics = false})
    extends Command<int> {
  this {
    argParser
      ..addOption(
        'widget',
        help:
            'Shoot this widget expression instead of preview files, '
            'e.g. \'PrimaryButton(label: "OK")\'.',
      )
      ..addMultiOption(
        'import',
        help:
            'File (under lib/) or package: URI the --widget needs imported. '
            'Repeatable; package:flutter/widgets.dart is always imported.',
      )
      ..addOption(
        'size',
        help:
            'Logical size of the --widget shot, e.g. 390x844; a width '
            'alone, e.g. 390x, to shoot it at that width and its own '
            'height; or $unboundedSize to shoot it at its own size with '
            'neither dimension bounded.',
      )
      ..addOption(
        'settle',
        help:
            'Milliseconds pumped once before capture, and again, in 16 ms '
            'frames, after each action.',
        defaultsTo: '${defaultSettle.inMilliseconds}',
      )
      ..addOption('shell', help: shellHelp)
      ..addMultiOption(
        'tap',
        help:
            'Tap this widget of every shot before the capture: '
            '$targetHelp. Repeatable; taps and --enter run in the order '
            'given.',
        splitCommas: false,
      )
      ..addMultiOption(
        'enter',
        help:
            'Enter text into this text field, as <target>=<text>, e.g. '
            'key:name=Koji. Repeatable.',
        splitCommas: false,
      )
      // Multi-options, so that a second --press is rejected rather than
      // silently replacing the first.
      ..addMultiOption(
        'press',
        help: 'Hold a pointer down on this widget through the capture.',
        splitCommas: false,
      )
      ..addMultiOption(
        'hover',
        help: 'Keep a mouse pointer over this widget through the capture.',
        splitCommas: false,
      )
      ..addMultiOption(
        'focus',
        help:
            'Give this widget keyboard focus, highlighted as with a '
            'keyboard.',
        splitCommas: false,
      )
      ..addOption(
        'capture',
        help:
            'What the PNG holds: the preview, or the whole screen (the '
            'viewport, with menus and dialogs above the preview).',
        allowed: [const PreviewCapture().name, const ScreenCapture().name],
        defaultsTo: _plain.capture.name,
      )
      ..addOption(
        'viewport',
        help:
            'Logical size of the screen for --capture screen, e.g. 390x844; '
            'the preview sits at its top left.',
      )
      ..addOption(
        'keyboard',
        help:
            'Lay out as with an on-screen keyboard this many logical pixels '
            'high, e.g. 336 (experimental); the keyboard is not drawn'
            '${semantics ? '' : ' (see --keyboard-tint)'}.',
      );
    // Paint only: the semantics tree has no keyboard.
    if (!semantics) {
      argParser.addOption(
        'keyboard-tint',
        help:
            'Paint the --keyboard area in this color, as RRGGBB or AARRGGBB, '
            'e.g. 9E9E9E.',
      );
    }
    argParser
      ..addMultiOption(
        'network-image',
        help:
            'Serve this file to Image.network for this URL, as <url>=<file>, '
            'e.g. https://example.com/avatar.png=test/images/avatar.png. '
            'Repeatable.',
        splitCommas: false,
      )
      ..addOption(
        'platform',
        help:
            'Draw the app as on this platform: its theme, page transitions, '
            'and adaptive widgets.',
        allowed: [for (final platform in ShotPlatform.values) platform.name],
        defaultsTo: _plain.platform.name,
      )
      ..addOption(
        'pixel-ratio',
        help:
            'Device pixel ratio the app is drawn at: pixels of the PNG per '
            'logical pixel, e.g. 3.',
        defaultsTo: formatNumber(_plain.pixelRatio),
      )
      ..addOption(
        'safe-area',
        help:
            'Lay out as on a device with these safe area insets, as '
            '<top>,<bottom> in logical pixels, e.g. 59,34; the status bar '
            'and home indicator are not drawn.',
      )
      ..addOption(
        'brightness',
        help:
            'Platform brightness reported to every preview that sets none '
            'of its own.',
        allowed: [
          for (final brightness in ShotBrightness.values) brightness.name,
        ],
        defaultsTo: _plain.brightness.name,
      )
      ..addOption(
        'text-scale',
        help:
            'Platform text scale reported to every preview that sets none '
            'of its own, e.g. 1.3.',
        defaultsTo: formatNumber(_plain.textScale),
      )
      ..addOption(
        'locale',
        help:
            'Locale reported as the device\'s, as a language, an optional '
            'script, and an optional region, e.g. ja-JP or zh-Hant-TW.',
      );
  }

  @override
  String get name => semantics ? 'semantics' : 'shot';

  @override
  String get description => semantics
      ? 'Draw the semantics tree of the previews in the named files, or of '
            'one --widget, to PNG as a new run.'
      : 'Render the previews in the named files, or one --widget, to PNG as '
            'a new run.';

  @override
  String get invocation =>
      'shutter $name <preview-file>... | shutter $name --widget <expression>';

  @override
  Future<int> run() async {
    final (:subject, :setup, :settle) = parseShot(
      argResults!,
      semantics: semantics,
    );
    final run = await shoot(context, subject, setup: setup, settle: settle);
    reportShots(run, ShutterIO.stdoutSink);
    return run.hasErrors ? 2 : ExitCode.success.code;
  }
}
