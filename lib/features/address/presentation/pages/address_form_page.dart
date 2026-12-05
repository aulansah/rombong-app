import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../address_providers.dart';
import '../../domain/entities/address.dart';
import '../../domain/usecases/address_usecases.dart';
import '../controllers/address_controllers.dart';
import '../widgets/osm_map.dart';

/// Add ([addressId] null) or edit an address. The point is picked on the
/// map; the fee is computed from it, so the text address is for the courier.
class AddressFormPage extends ConsumerWidget {
  const AddressFormPage({super.key, this.addressId});
  final String? addressId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = addressId;
    if (id == null) return const _AddressForm(initial: null);

    final list = ref.watch(addressListControllerProvider);
    final matches = list.value?.where((a) => a.id == id) ?? const <Address>[];
    final match = matches.isEmpty ? null : matches.first;
    return switch (list) {
      AsyncValue(hasValue: true) when match != null => _AddressForm(initial: match),
      AsyncValue(hasValue: true) => Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Alamat tidak ditemukan')),
        ),
      _ => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
    };
  }
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({required this.initial});
  final Address? initial;

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  /// Start a new address near the middle of Depok, not on top of the store.
  static const _start = GeoPoint(-6.394, 106.8225);

  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.initial?.label ?? 'Rumah');
  late final _name = TextEditingController(text: widget.initial?.recipientName ?? '');
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final _line = TextEditingController(text: widget.initial?.addressLine ?? '');
  late final _city = TextEditingController(text: widget.initial?.city ?? '');
  late final _postal = TextEditingController(text: widget.initial?.postalCode ?? '');
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  final _search = TextEditingController();

  late GeoPoint _point = widget.initial?.point ?? _start;
  late bool _isDefault = widget.initial?.isDefault ?? false;
  List<PlaceResult> _results = const [];
  bool _searching = false;
  bool _saving = false;
  Failure? _error;

  @override
  void dispose() {
    for (final c in [_label, _name, _phone, _line, _city, _postal, _notes, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _find() async {
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final result = await ref.read(searchPlacesUseCaseProvider)(_search.text);
    if (!mounted) return;
    setState(() => _searching = false);
    switch (result) {
      case Ok(:final value):
        setState(() => _results = value);
        if (value.isEmpty) _snack('Lokasi tidak ditemukan. Coba nama jalan atau kelurahan.');
      case Err():
        _snack('Pencarian gagal. Geser peta secara manual.');
    }
  }

  void _pick(PlaceResult place) {
    setState(() {
      _point = place.point;
      _results = const [];
      if (_line.text.trim().isEmpty) _line.text = place.shortName;
    });
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = AddressDraft(
      label: _label.text,
      recipientName: _name.text,
      phone: _phone.text,
      addressLine: _line.text,
      city: _city.text,
      postalCode: _postal.text,
      notes: _notes.text,
      point: _point,
      isDefault: _isDefault,
    );
    final result = await ref.read(addressListControllerProvider.notifier).save(draft, id: widget.initial?.id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        _snack('Alamat disimpan');
        context.pop();
      case Err(:final failure):
        setState(() {
          _saving = false;
          _error = failure;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    return Scaffold(
      appBar: AppBar(title: Text(widget.initial == null ? 'Alamat baru' : 'Ubah alamat')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.space16),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _find(),
                    decoration: const InputDecoration(
                      hintText: 'Cari jalan, kelurahan, atau tempat',
                      prefixIcon: Icon(Icons.search, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: AppSizes.space8),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _searching ? null : _find,
                    child: _searching
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Cari'),
                  ),
                ),
              ],
            ),
            if (_results.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: AppSizes.space8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSizes.radius12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    for (final r in _results)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined, size: 20),
                        title: Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => _pick(r),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: AppSizes.space12),
            OsmMap(point: _point, height: 260, onMove: (p) => setState(() => _point = p)),
            const SizedBox(height: AppSizes.space8),
            Text('Geser peta sampai pin tepat di rumahmu. Ongkir dihitung dari titik ini.', style: muted),
            const SizedBox(height: AppSizes.space20),
            if (_error != null) ...[ErrorBanner.fromError(_error!), const SizedBox(height: AppSizes.space12)],
            AppTextField(label: 'Label', controller: _label, hint: 'Rumah, Kantor', validator: AddressValidators.label),
            const SizedBox(height: AppSizes.space12),
            AppTextField(
              label: 'Nama penerima',
              controller: _name,
              icon: Icons.person_outline,
              validator: AddressValidators.name,
              autofillHints: const [AutofillHints.name],
            ),
            const SizedBox(height: AppSizes.space12),
            AppTextField(
              label: 'Nomor HP',
              controller: _phone,
              icon: Icons.phone_outlined,
              hint: '0812…',
              keyboardType: TextInputType.phone,
              validator: AddressValidators.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
            ),
            const SizedBox(height: AppSizes.space12),
            AppTextField(
              label: 'Alamat lengkap',
              controller: _line,
              icon: Icons.home_outlined,
              hint: 'Jalan, nomor rumah, RT/RW',
              validator: AddressValidators.addressLine,
            ),
            const SizedBox(height: AppSizes.space12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: AppTextField(label: 'Kota', controller: _city, validator: AddressValidators.city),
                ),
                const SizedBox(width: AppSizes.space12),
                Expanded(
                  flex: 2,
                  child: AppTextField(
                    label: 'Kode pos',
                    controller: _postal,
                    keyboardType: TextInputType.number,
                    validator: AddressValidators.postalCode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.space12),
            AppTextField(label: 'Patokan (opsional)', controller: _notes, hint: 'Pagar hijau, sebelah masjid'),
            const SizedBox(height: AppSizes.space8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Jadikan alamat utama', style: AppTextStyles.body),
              value: _isDefault,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                setState(() => _isDefault = v);
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(label: 'Simpan alamat', loading: _saving, onPressed: _saving ? null : _save),
        ),
      ),
    );
  }
}
