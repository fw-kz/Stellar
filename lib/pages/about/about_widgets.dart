import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/symbols.dart';

void _showMessage(BuildContext context, String message) {
  KazumiDialog.showToast(context: context, message: message);
}

Future<void> openAboutLink(BuildContext context, String url) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {}
  if (context.mounted) _showMessage(context, 'Couldn\'t open the link. Try again later');
}

class AboutContent extends StatelessWidget {
  const AboutContent({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16,
              8 + MediaQuery.paddingOf(context).top, 16,
              32 + MediaQuery.paddingOf(context).bottom),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const LargeTitleHeading(inset: 8), ...children],
              ),
            ),
          ),
        ),
      );
}

class AboutLinkTile extends StatelessWidget with GroupedRow {
  const AboutLinkTile({
    super.key,
    required this.icon,
    required this.title,
    required String url,
    this.subtitle,
  })  : _url = url,
        _route = null;

  const AboutLinkTile.route({
    super.key,
    required this.icon,
    required this.title,
    required String route,
    this.subtitle,
  })  : _route = route,
        _url = null;

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? _url;
  final String? _route;

  @override
  bool get hasLeading => true;

  @override
  Widget build(BuildContext context) => Semantics(
        link: _url != null,
        child: SettingsTile(
          leading: icon,
          title: Text(title),
          description: subtitle == null ? null : Text(subtitle!),
          trailing: _url == null
              ? const SettingsChevron()
              : const SFIcon(SF.openOut, size: 17),
          onPressed: (_) => _url != null
              ? openAboutLink(context, _url)
              : context.pushNamed(_route!),
        ),
      );
}
