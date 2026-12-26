import 'dart:async';

import 'package:dlna_dart/dlna.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class RemotePlay {
  Future<void> castVideo(String video, {required String title}) async {
    final searcher = DLNAManager();
    final dlna = await searcher.start();
    StreamSubscription<Map<String, DLNADevice>>? subscription;
    final loggedDevices = <String>{};
    List<Widget> dlnaDevice = [];
    await KazumiDialog.show(builder: (BuildContext context) {
      return StatefulBuilder(builder: (context, setState) {
        return AlertDialog(
          title: const Text('Cast'),
          content: SingleChildScrollView(
            child: Column(
              children: dlnaDevice,
            ),
          ),
          actions: [
            const SizedBox(width: 20),
            TextButton(
              onPressed: () {
                KazumiDialog.dismiss();
              },
              child: Text(
                'Quit',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            ),
            TextButton(
                onPressed: () {
                  KazumiDialog.showToast(
                    message: 'Searching',
                  );
                  // The device stream is single-subscription.
                  subscription ??= dlna.devices.stream.listen((deviceList) {
                    final tiles = <Widget>[];
                    deviceList.forEach((key, value) {
                      final castable = _supportsAVTransport(value);
                      if (loggedDevices.add(key)) {
                        KazumiLogger().i(
                            'RemotePlay: found ${value.info.friendlyName} ${value.info.deviceType} ${value.info.URLBase}${castable ? '' : ', skipped without AVTransport'}');
                      }
                      if (!castable) {
                        return;
                      }
                      final typeName = _deviceTypeName(value.info.deviceType);
                      tiles.add(ListTile(
                          leading: _deviceUPnPIcon(typeName),
                          title: Text(value.info.friendlyName),
                          subtitle: Text(typeName),
                          onTap: () async {
                            try {
                              KazumiDialog.showToast(
                                message: 'Casting to ${value.info.friendlyName}',
                              );
                              await value.setUrl(video, title: title);
                              await value.play();
                            } catch (e) {
                              KazumiLogger().e(
                                  'RemotePlay: failed to cast to device',
                                  error: e);
                              KazumiDialog.showToast(
                                message: 'DLNA problem: $e \nReopen casting or choose another device',
                              );
                            }
                          }));
                    });
                    // Also rebuild when empty, so pruned devices disappear.
                    setState(() {
                      dlnaDevice = tiles;
                    });
                  });
                },
                child: Text(
                  'Search',
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.outline),
                )),
          ],
        );
      });
    }, onDismiss: () {
      subscription?.cancel();
      searcher.stop();
    });
  }

  // DLNADevice.controlURL resolves every cast request through this service.
  bool _supportsAVTransport(DLNADevice device) {
    return device.info.serviceList
        .any((service) => '${service['serviceId']}'.contains('AVTransport'));
  }

  String _deviceTypeName(String deviceType) {
    final parts = deviceType.split(':');
    return parts.length > 3 ? parts[3] : deviceType;
  }

  SFIcon _deviceUPnPIcon(String deviceType) {
    switch (deviceType) {
      case 'MediaRenderer':
        return const SFIcon(SF.cast);
      case 'MediaServer':
        return const SFIcon(SF.cast);
      case 'InternetGatewayDevice':
        return const SFIcon(SF.router);
      case 'BasicDevice':
        return const SFIcon(SF.devices);
      case 'DimmableLight':
        return const SFIcon(SF.bulb);
      case 'WLANAccessPoint':
        return const SFIcon(SF.lan);
      case 'WLANConnectionDevice':
        return const SFIcon(SF.signal);
      case 'Printer':
        return const SFIcon(SF.printer);
      case 'Scanner':
        return const SFIcon(SF.scanner);
      case 'DigitalSecurityCamera':
        return const SFIcon(SF.camera);
      default:
        return const SFIcon(SF.help);
    }
  }
}
