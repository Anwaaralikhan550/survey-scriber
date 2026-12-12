import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The Google Maps search for a property (client, 11 Dec 2026: "No Google Map link for the property being inspected in the
/// booking"). Every part of the address is one line in the booking; Maps wants them in one line, separated by commas.
Uri googleMapsUri(String address) {
  final line = address
      .split(RegExp(r'[\r\n]+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .join(', ');
  return Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': line});
}

/// Opens the property in Google Maps (the Maps app when the phone has it, the browser otherwise).
Future<void> openInGoogleMaps(BuildContext context, String address) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await launchUrl(googleMapsUri(address), mode: LaunchMode.externalApplication);
  } on Object {
    opened = false;
  }
  if (!opened) {
    messenger?.showSnackBar(const SnackBar(content: Text('Could not open Google Maps on this phone.')));
  }
}
