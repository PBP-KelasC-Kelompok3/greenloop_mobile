import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/format_labels.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../../shared/data/product_categories.dart';
import '../../auth/services/auth_service.dart';
import '../data/admin_management_service.dart';
import 'admin_widgets.dart';

class AdminCatalogPage extends StatefulWidget {
  const AdminCatalogPage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<AdminCatalogPage> createState() => _AdminCatalogPageState();
}

class _AdminCatalogPageState extends State<AdminCatalogPage> {
  late final AdminManagementService _service;
  final _search = TextEditingController();
  List<AdminProduct> _products = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = AdminManagementService(widget.authService ?? defaultAuthService);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.products();
      if (mounted) setState(() => _products = rows);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([AdminProduct? product]) async {
    final result = await Navigator.of(context).push<_ProductFormResult>(
      MaterialPageRoute(
        builder: (_) => _ProductForm(
          product: product,
          onSave: (draft) => _service.saveProduct(
            id: product?.id,
            fields: draft.fields,
            imageBytes: draft.imageBytes,
            filename: draft.filename,
          ),
        ),
      ),
    );
    if (result == null) return;
    if (result.deleteProduct && product != null) {
      await _delete(product);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          product == null
              ? 'Produk berhasil ditambahkan.'
              : 'Perubahan produk berhasil disimpan.',
        ),
      ),
    );
    await _load();
  }

  Future<void> _delete(AdminProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('${product.name} tidak akan bisa dipesan lagi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: GreenLoopColors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteProduct(product.id);
      if (!mounted) return;
      _showMessage('Produk dihapus dari katalog.');
      await _load();
    } catch (error) {
      if (mounted) _showMessage('$error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _preview() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CatalogPreview(products: _products),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final visible = _products
        .where((product) => product.name.toLowerCase().contains(query))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: GreenLoopColors.surface,
      appBar: AppBar(
        toolbarHeight: 62,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Katalog Produk', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 6),
                const AdminFloatingEmoji(emoji: '\u{1F9FC}', size: 17),
              ],
            ),
            Text(
              _countLabel,
              style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted),
            ),
          ],
        ),
        actions: [
          IconButton.filled(
            onPressed: () => _edit(),
            tooltip: 'Tambah produk',
            style: IconButton.styleFrom(
              backgroundColor: GreenLoopColors.forest2,
              foregroundColor: Colors.white,
              minimumSize: const Size(38, 38),
            ),
            icon: const Icon(Icons.add, size: 20),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'Cari produk...',
                      hintStyle: const TextStyle(fontSize: 11),
                      prefixIcon: const Icon(Icons.search, size: 17),
                      prefixIconConstraints: const BoxConstraints(minWidth: 35),
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close, size: 15),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                TextButton.icon(
                  onPressed: _preview,
                  style: TextButton.styleFrom(
                    backgroundColor: GreenLoopColors.green100,
                    foregroundColor: GreenLoopColors.forest2,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 14),
                  label: const Text('Pratinjau', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 9),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _CatalogNotice(
                icon: Icons.cloud_off_outlined,
                title: 'Katalog belum dapat dimuat',
                detail: _error!,
                action: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              )
            else if (_products.isEmpty)
              _CatalogNotice(
                icon: Icons.inventory_2_outlined,
                title: 'Katalog masih kosong',
                detail: 'Tambahkan produk agar bisa dilihat dan dipesan oleh Mitra maupun Konsumen.',
              )
            else if (visible.isEmpty)
              _CatalogNotice(
                icon: Icons.search_off_outlined,
                title: 'Produk tidak ditemukan',
                detail: 'Coba kata kunci nama produk yang lain.',
              )
            else ...[
              for (final product in visible)
                _ProductCard(
                  product: product,
                  onEdit: () => _edit(product),
                  onDelete: () => _delete(product),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String get _countLabel => _loading
      ? 'Memuat katalog...'
      : _error != null
      ? 'Katalog belum tersambung'
      : '${_products.length} produk · tambah, ubah, hapus';
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onEdit,
    required this.onDelete,
  });

  final AdminProduct product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: GreenLoopColors.border),
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: product.imageUrl == null
              ? _productPlaceholder()
              : Image.network(
                  product.imageUrl!,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _productPlaceholder(),
                ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (product.category.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  product.category,
                  style: const TextStyle(
                    fontSize: 9,
                    color: GreenLoopColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                'Ritel ${_formatPrice(product.priceB2c)}  ·  Grosir ${_formatPrice(product.priceB2b)}',
                style: const TextStyle(
                  color: GreenLoopColors.forest2,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                'Stok ${product.stock} · ${product.weightGrams} gram/unit',
                style: const TextStyle(
                  fontSize: 9,
                  color: GreenLoopColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        _ProductActionButton(
          icon: Icons.edit_outlined,
          color: GreenLoopColors.muted,
          tooltip: 'Edit produk',
          onTap: onEdit,
        ),
        const SizedBox(width: 4),
        _ProductActionButton(
          icon: Icons.delete_outline,
          color: GreenLoopColors.red,
          tooltip: 'Hapus produk',
          onTap: onDelete,
        ),
      ],
    ),
  );
}

Widget _productPlaceholder() => Container(
  width: 52,
  height: 52,
  color: GreenLoopColors.mint,
  alignment: Alignment.center,
  child: const Icon(Icons.soap_outlined, color: GreenLoopColors.forest2),
);

class _ProductActionButton extends StatelessWidget {
  const _ProductActionButton({required this.icon, required this.color, required this.tooltip, required this.onTap});
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 27,
    height: 30,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: GreenLoopColors.surface,
        foregroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      icon: Icon(icon, size: 14),
    ),
  );
}

class _CatalogPreview extends StatelessWidget {
  const _CatalogPreview({required this.products});
  final List<AdminProduct> products;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .72,
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 4, 18, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pratinjau Katalog', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text('Produk seperti yang tersimpan di katalog', style: TextStyle(fontSize: 11, color: GreenLoopColors.muted)),
            ]),
          ),
        ),
        Expanded(
          child: products.isEmpty
              ? const Center(child: Text('Belum ada produk untuk ditampilkan.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: GreenLoopColors.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: product.imageUrl == null
                              ? _productPlaceholder()
                              : Image.network(product.imageUrl!, width: 48, height: 48, fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _productPlaceholder()),
                        ),
                        const SizedBox(width: 9),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          Text('Ritel ${_formatPrice(product.priceB2c)} · Grosir ${_formatPrice(product.priceB2b)}', style: const TextStyle(fontSize: 10, color: GreenLoopColors.forest2)),
                          Text('Stok ${product.stock} · ${product.weightGrams} g', style: const TextStyle(fontSize: 9, color: GreenLoopColors.muted)),
                        ])),
                      ]),
                    );
                  },
                ),
        ),
      ]),
    ),
  );
}

class _CatalogNotice extends StatelessWidget {
  const _CatalogNotice({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: GreenLoopColors.border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: GreenLoopColors.mint,
          child: Icon(icon, color: GreenLoopColors.forest2),
        ),
        const SizedBox(height: 11),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: GreenLoopColors.muted),
        ),
        ?action,
      ],
    ),
  );
}

class _ProductFormResult {
  const _ProductFormResult({
    this.fields = const {},
    this.imageBytes,
    this.filename,
    this.deleteProduct = false,
  });

  final Map<String, String> fields;
  final List<int>? imageBytes;
  final String? filename;
  final bool deleteProduct;
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({required this.onSave, this.product});

  final AdminProduct? product;
  final Future<void> Function(_ProductFormResult draft) onSave;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _description = TextEditingController(
    text: widget.product?.description ?? '',
  );
  late final _priceB2c = TextEditingController(
    text: widget.product == null
        ? ''
        : ThousandsInputFormatter.format('${widget.product!.priceB2c}'),
  );
  late final _priceB2b = TextEditingController(
    text: widget.product == null
        ? ''
        : ThousandsInputFormatter.format('${widget.product!.priceB2b}'),
  );
  late final _stock = TextEditingController(
    text: widget.product == null ? '' : '${widget.product!.stock}',
  );
  late final _weight = TextEditingController(
    text: widget.product == null ? '' : '${widget.product!.weightGrams}',
  );
  late String _category = _initialCategory;
  final _otherCategory = TextEditingController();

  /// Jenisnya memang tersimpan sebagai 'Lainnya', jadi nama boleh kosong.
  bool get _savedAsOther => widget.product?.category == 'Lainnya';

  String get _initialCategory {
    final current = widget.product?.category ?? '';
    if (current.isEmpty) return greenLoopProductCategories.first;
    return current;
  }
  List<int>? _imageBytes;
  String? _filename;
  bool _saving = false;
  String? _saveError;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _priceB2c.dispose();
    _priceB2b.dispose();
    _stock.dispose();
    _weight.dispose();
    _otherCategory.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi' : null;

  String? _positive(String? value) {
    final number = int.tryParse((value ?? '').replaceAll('.', ''));
    return number == null || number < 1 ? 'Masukkan angka lebih dari 0' : null;
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1400,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _filename = picked.name;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final draft = _ProductFormResult(
      fields: {
        'name': _name.text.trim(),
        'category': _category == 'Lainnya'
            ? _otherCategory.text.trim().isEmpty
                  ? 'Lainnya'
                  : _otherCategory.text.trim()
            : _category,
        'description': _description.text.trim(),
        'price_b2c': _priceB2c.text.replaceAll('.', '').trim(),
        'price_b2b': _priceB2b.text.replaceAll('.', '').trim(),
        'stock': _stock.text.trim(),
        'weight_grams': _weight.text.trim(),
      },
      imageBytes: _imageBytes,
      filename: _filename,
    );
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await widget.onSave(draft);
      if (mounted) Navigator.pop(context, draft);
    } catch (error) {
      if (mounted) {
        setState(() => _saveError = '$error');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _delete() => Navigator.pop(
    context,
    const _ProductFormResult(deleteProduct: true),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: GreenLoopColors.surface,
    appBar: AppBar(
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.product == null ? 'Tambah Produk' : 'Ubah Produk', style: const TextStyle(fontSize: 16)),
        if (widget.product != null) Text(widget.product!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: GreenLoopColors.muted, fontWeight: FontWeight.w400)),
      ]),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          _formLabel('Foto Produk'),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: GreenLoopColors.border), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _imageBytes != null
                    ? Image.memory(Uint8List.fromList(_imageBytes!), width: 56, height: 56, fit: BoxFit.cover)
                    : widget.product?.imageUrl != null
                        ? Image.network(widget.product!.imageUrl!, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, _, _) => _productPlaceholder())
                        : _productPlaceholder(),
              ),
              const SizedBox(width: 9),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('JPG/PNG, maks. 2 MB', style: TextStyle(fontSize: 10, color: GreenLoopColors.muted)),
              ])),
              TextButton.icon(
                onPressed: _saving ? null : _pickImage,
                style: TextButton.styleFrom(backgroundColor: GreenLoopColors.green100, foregroundColor: GreenLoopColors.forest2, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7)),
                icon: const Icon(Icons.upload_outlined, size: 13),
                label: Text(_filename != null ? 'Dipilih' : widget.product?.imageUrl == null ? 'Pilih Foto' : 'Ganti Foto', style: const TextStyle(fontSize: 10)),
              ),
            ]),
          ),
          const SizedBox(height: 9),
          _formLabel('Nama Produk'),
          TextFormField(controller: _name, style: const TextStyle(fontSize: 12), decoration: _formDecoration('Nama produk'), validator: _required),
          const SizedBox(height: 8),
          _formLabel('Jenis Produk'),
          DropdownButtonFormField<String>(
            initialValue: _category,
            style: const TextStyle(
              fontFamily: GreenLoopTypography.fontFamily,
              fontSize: 12,
              color: GreenLoopColors.ink,
            ),
            decoration: _formDecoration('Jenis sabun / produk'),
            items: [
              ...greenLoopProductCategories.map((category) => DropdownMenuItem(value: category, child: Text(category))),
              if (widget.product != null && widget.product!.category.trim().isNotEmpty && !greenLoopProductCategories.contains(widget.product!.category))
                DropdownMenuItem(value: widget.product!.category, child: Text(widget.product!.category)),
            ],
            onChanged: (value) { if (value != null) setState(() => _category = value); },
          ),
          if (_category == 'Lainnya') ...[
            const SizedBox(height: 7),
            TextFormField(controller: _otherCategory, style: const TextStyle(fontSize: 12), decoration: _formDecoration(_savedAsOther ? 'Nama jenis produk (opsional)' : 'Nama jenis produk'), validator: (value) => _savedAsOther ? null : value == null || value.trim().isEmpty ? 'Isi jenis produk' : null),
          ],
          const SizedBox(height: 8),
          _formLabel('Deskripsi'),
          TextFormField(controller: _description, maxLines: 3, style: const TextStyle(fontSize: 12, height: 1.3), decoration: _formDecoration('Deskripsi produk'), validator: _required),
          const SizedBox(height: 9),
          Row(children: [
            Expanded(child: _labeledInput('Harga Ritel (Rp)', _priceB2c, validator: _positive, thousands: true)),
            const SizedBox(width: 7),
            Expanded(child: _labeledInput('Harga Grosir (Rp)', _priceB2b, validator: _positive, thousands: true)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _labeledInput('Stok', _stock, validator: _positive, icon: Icons.inventory_2_outlined)),
            const SizedBox(width: 7),
            Expanded(child: _labeledInput('Berat (gram)', _weight, validator: _positive, icon: Icons.scale_outlined)),
          ]),
          const Padding(padding: EdgeInsets.only(top: 5, left: 1), child: Text('Berat dipakai untuk menghitung ongkir RajaOngkir.', style: TextStyle(fontSize: 8, color: GreenLoopColors.muted))),
          const SizedBox(height: 8),
          if (_saveError != null)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: GreenLoopColors.red100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _saveError!,
                style: const TextStyle(
                  color: GreenLoopColors.red,
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + MediaQuery.viewInsetsOf(context).bottom),
        child: Row(children: [
          if (widget.product != null) ...[
            Expanded(flex: 2, child: OutlinedButton.icon(
              onPressed: _saving ? null : _delete,
              style: OutlinedButton.styleFrom(backgroundColor: GreenLoopColors.red100, foregroundColor: GreenLoopColors.red, side: BorderSide.none, padding: const EdgeInsets.symmetric(vertical: 12)),
              icon: const Icon(Icons.delete_outline, size: 14),
              label: const Text('Hapus', style: TextStyle(fontSize: 12)),
            )),
            const SizedBox(width: 7),
          ],
          Expanded(flex: 4, child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.product == null ? 'Simpan Produk' : 'Simpan Perubahan', style: const TextStyle(fontSize: 12)),
          )),
        ]),
      ),
    ),
  );

  Widget _formLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4, left: 1),
    child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
  );

  InputDecoration _formDecoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 11, color: GreenLoopColors.muted),
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    isDense: true,
  );

  Widget _labeledInput(String label, TextEditingController controller, {String? Function(String?)? validator, IconData? icon, bool thousands = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _formLabel(label),
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: thousands ? const [ThousandsInputFormatter()] : null,
        style: const TextStyle(fontSize: 11),
        decoration: _formDecoration(label).copyWith(prefixIcon: icon == null ? null : Icon(icon, size: 13), prefixIconConstraints: const BoxConstraints(minWidth: 30)),
        validator: validator,
      ),
    ],
  );
}

String _formatPrice(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
