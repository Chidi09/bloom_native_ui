import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const PlatformSheetsCatalog()));
}

class PlatformSheetsCatalog extends StatefulWidget {
  const PlatformSheetsCatalog({super.key});

  @override
  State<PlatformSheetsCatalog> createState() => _PlatformSheetsCatalogState();
}

class _PlatformSheetsCatalogState extends State<PlatformSheetsCatalog> {
  bool _showSafari = false;
  bool _showContacts = false;
  bool _showMail = false;
  bool _showMessage = false;
  bool _showEventEditor = false;
  String _status = 'Ready. Nothing is presented automatically.';

  void _report(String value) {
    if (mounted) setState(() => _status = value);
  }

  void _dismiss(void Function(bool) update, String label) {
    update(false);
    _report('$label dismissed.');
  }

  BloomNativeNode _button(
    String label,
    void Function(bool) update,
  ) =>
      BloomNativeButton(
        label: label,
        onPressed: () {
          setState(() {
            update(true);
            _status = 'Opening $label…';
          });
        },
      );

  BloomNativeNode get _catalog => BloomNativeNavigation(
        title: 'Platform sheets',
        child: BloomNativeList(children: [
          BloomNativeSection(title: 'Status', children: [
            BloomNativeText(_status, maxLines: 4),
          ]),
          BloomNativeSection(title: 'Apple system interfaces', children: [
            _button('Open Safari', (value) => _showSafari = value),
            _button('Choose a contact', (value) => _showContacts = value),
            _button('Compose mail', (value) => _showMail = value),
            _button('Compose a message', (value) => _showMessage = value),
            _button(
                'Edit a calendar event', (value) => _showEventEditor = value),
          ]),
          BloomNativeSection(title: 'Behavior', children: [
            BloomNativeText(
              'Cancel each interface to verify dismissal. Mail and Messages may report unavailable on a simulator without configured services.',
            ),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final eventEnd = DateTime.now().add(const Duration(hours: 1));
    final eventStart = eventEnd.subtract(const Duration(hours: 1));

    final editor = BloomNativeEventEditor(
      child: _catalog,
      isPresented: _showEventEditor,
      title: 'Bloom platform sheet review',
      notes: 'Created only if saved in the native Calendar editor.',
      startDate: eventStart,
      endDate: eventEnd,
      onDismiss: () =>
          _dismiss((value) => _showEventEditor = value, 'Calendar editor'),
      onResult: (result) => _report('Calendar editor: ${result['status']}'),
      onError: (error) => _report('Calendar editor error: ${error['message']}'),
    );
    final messages = BloomNativeMessageComposer(
      child: editor,
      isPresented: _showMessage,
      body: 'This is a native composer preview.',
      onDismiss: () => _dismiss((value) => _showMessage = value, 'Messages'),
      onResult: (result) => _report('Messages: $result'),
      onError: (error) => _report('Messages unavailable: ${error['message']}'),
    );
    final mail = BloomNativeMailComposer(
      child: messages,
      isPresented: _showMail,
      subject: 'Bloom native UI',
      body: 'This is a native composer preview.',
      onDismiss: () => _dismiss((value) => _showMail = value, 'Mail'),
      onResult: (result) => _report('Mail: $result'),
      onError: (error) => _report('Mail unavailable: ${error['message']}'),
    );
    final contacts = BloomNativeContactPicker(
      child: mail,
      isPresented: _showContacts,
      onDismiss: () => _dismiss((value) => _showContacts = value, 'Contacts'),
      onSelected: (contact) => _report(
        'Selected ${contact['givenName'] ?? ''} ${contact['familyName'] ?? ''}'
            .trim(),
      ),
    );
    final safari = BloomNativeSafariSheet(
      child: contacts,
      isPresented: _showSafari,
      url: Uri.https('developer.apple.com'),
      onDismiss: () => _dismiss((value) => _showSafari = value, 'Safari'),
      onInitialLoad: (loaded) => _report('Safari initial load: $loaded'),
      onInitialRedirect: (url) => _report('Safari redirected to $url'),
    );

    return WidgetsApp(
      color: const Color(0xff007aff),
      builder: (context, _) => Directionality(
        textDirection: TextDirection.ltr,
        child: BloomNativeView(
          child: safari,
          fallback: const Center(
            child: Text('These native platform sheets are available on iOS.'),
          ),
          onError: _report,
        ),
      ),
    );
  }
}
