import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models.dart';
import '../../services/cloudinary_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Manager: add and remove the campus events shown on the customer home page.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = [...s.events]..sort((a, b) => a.date.compareTo(b.date));
    return Scaffold(
      appBar: AppBar(title: const Text('Campus events')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: const Text('Add event'),
      ),
      body: list.isEmpty
          ? const EmptyState(Icons.event_outlined, 'No events yet',
              subtitle: 'Tap "Add event" to show one on the customer home page.')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 20),
              itemBuilder: (_, i) {
                final e = list[i];
                final past = e.date.isBefore(DateTime.now());
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.title,
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: past ? Brand.grey : null)),
                  leading: Icon(e.media.isEmpty
                      ? Icons.event_outlined
                      : (e.isVideo ? Icons.movie_outlined : Icons.image_outlined)),
                  subtitle: Text('${fmtDateTime(e.date)} - ${e.where}'
                      '${past ? '  (finished, hidden from customers)' : ''}'),
                  onTap: () => _edit(context, existing: e),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Brand.danger),
                    onPressed: () async {
                      final ok = await confirmDialog(
                          context, 'Delete this event?', e.title,
                          confirm: 'Delete', danger: true);
                      if (!ok) return;
                      final err = await s.deleteEvent(e.id);
                      if (err != null && context.mounted) toast(context, err);
                    },
                  ),
                );
              },
            ),
    );
  }

  Future<void> _edit(BuildContext context, {CampusEvent? existing}) async {
    final s = context.read<AppState>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EventSheet(state: s, existing: existing),
    );
  }
}

/// The add / edit sheet. It owns its text controllers, so they are disposed together with the
/// sheet (after its closing animation), not while the sheet is still on screen.
class _EventSheet extends StatefulWidget {
  final AppState state;
  final CampusEvent? existing;
  const _EventSheet({required this.state, this.existing});

  @override
  State<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<_EventSheet> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _where = TextEditingController(text: widget.existing?.where ?? '');
  late final _blurb = TextEditingController(text: widget.existing?.blurb ?? '');
  late DateTime _date =
      widget.existing?.date ?? DateTime.now().add(const Duration(days: 1));
  late String _media = widget.existing?.media ?? '';
  late bool _isVideo = widget.existing?.isVideo ?? false;
  bool _uploading = false;

  @override
  void dispose() {
    _title.dispose();
    _where.dispose();
    _blurb.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (t == null || !mounted) return;
    setState(() => _date = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _upload({required bool video}) async {
    if (!CloudinaryService.isConfigured) {
      toast(context, 'Set up Cloudinary first (see the guide).');
      return;
    }
    setState(() => _uploading = true);
    try {
      final picker = ImagePicker();
      final String url;
      if (video) {
        final x = await picker.pickVideo(
            source: ImageSource.gallery, maxDuration: const Duration(seconds: 30));
        if (x == null) return;
        url = await CloudinaryService.uploadVideo(await x.readAsBytes());
      } else {
        final x = await picker.pickImage(
            source: ImageSource.gallery, maxWidth: 1400, imageQuality: 80);
        if (x == null) return;
        url = await CloudinaryService.uploadImage(await x.readAsBytes());
      }
      if (!mounted) return;
      setState(() {
        _media = url;
        _isVideo = video;
      });
    } on String catch (m) {
      if (mounted) toast(context, m);
    } catch (_) {
      if (mounted) toast(context, video ? 'Could not open the video.' : 'Could not open the photo.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      toast(context, 'Enter the event name');
      return;
    }
    final s = widget.state;
    setState(() => _uploading = true);
    final err = await s.saveEvent(CampusEvent(
        widget.existing?.id ?? s.newEventId(),
        _title.text.trim(),
        _date,
        _where.text.trim(),
        _blurb.text.trim(),
        media: _media,
        isVideo: _isVideo));
    if (!mounted) return;
    setState(() => _uploading = false);
    if (err != null) {
      toast(context, err);
      return;
    }
    Navigator.pop(context);
    toast(context, 'Event saved. Customers see it on their Home page until it has finished.');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Event name')),
          const SizedBox(height: 12),
          TextField(controller: _where, decoration: const InputDecoration(labelText: 'Where')),
          const SizedBox(height: 12),
          TextField(
              controller: _blurb,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Short description')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text(fmtDateTime(_date)),
            onPressed: _pickDate,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.photo_outlined),
                label: const Text('Banner photo'),
                onPressed: _uploading ? null : () => _upload(video: false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Banner video'),
                onPressed: _uploading ? null : () => _upload(video: true),
              ),
            ),
          ]),
          if (_uploading)
            const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          if (_media.isNotEmpty && !_uploading)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_isVideo ? Icons.movie_outlined : Icons.image_outlined,
                  color: Brand.success),
              title: Text(_isVideo ? 'Video banner added' : 'Photo banner added'),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _media = '';
                  _isVideo = false;
                }),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _uploading ? null : _save,
              child: const Text('Save event'),
            ),
          ),
        ]),
      ),
    );
  }
}
