import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dues/presentation/widgets/dues_visuals.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'finance_widgets.dart';

class TreasuryDialog extends ConsumerStatefulWidget {
  const TreasuryDialog.collect(
      {super.key, required this.available, this.communityId})
      : bank = null;
  const TreasuryDialog.bank({super.key, required CentralBank this.bank})
      : available = 0,
        communityId = null;
  final int available;
  final String? communityId;
  final CentralBank? bank;
  @override
  ConsumerState<TreasuryDialog> createState() => _TreasuryDialogState();
}

class _TreasuryDialogState extends ConsumerState<TreasuryDialog> {
  final form = GlobalKey<FormState>();
  late final bankName = TextEditingController(text: widget.bank?.bankName);
  late final number = TextEditingController(text: widget.bank?.number);
  late final holder = TextEditingController(text: widget.bank?.holder);
  final amount = TextEditingController(), pin = TextEditingController();
  final requestId = financeRequestId();
  bool busy = false, submitted = false;
  String? error;

  @override
  void dispose() {
    for (final c in [bankName, number, holder, amount, pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !(form.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      submitted = true;
      error = null;
    });
    try {
      final repo = ref.read(financeRepositoryProvider);
      final bank = widget.bank;
      if (bank != null) {
        await repo.changeBank({
          'bank_name': bankName.text.trim(),
          'account_number': number.text.trim(),
          'account_name': holder.text.trim(),
          'expected_version': bank.version,
          'pin': pin.text
        });
        ref.invalidate(centralBankProvider);
      } else {
        await repo.collectIncome(widget.communityId, {
          'amount': int.parse(amount.text),
          'pin': pin.text,
          'idempotency_key': requestId
        });
        invalidateFinance(ref.invalidate);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => error = financeErrorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bank = widget.bank != null;
    return PopScope(
        canPop: !busy,
        child: AlertDialog(
          scrollable: true,
          title: Text(bank ? 'Rekening pusat CEO' : 'Pindahkan pendapatan'),
          content: Form(
              key: form,
              child: SizedBox(
                  width: 420,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (bank) ...[
                      const Text(
                          'Semua top up berikutnya menampilkan rekening ini.'),
                      for (final (c, label, limit) in [
                        (bankName, 'Nama bank', 100),
                        (number, 'Nomor rekening', 34),
                        (holder, 'Nama pemilik rekening', 150)
                      ])
                        TextFormField(
                            controller: c,
                            enabled: !busy,
                            maxLength: limit,
                            keyboardType: c == number
                                ? TextInputType.number
                                : TextInputType.text,
                            inputFormatters: c == number
                                ? [FilteringTextInputFormatter.digitsOnly]
                                : null,
                            decoration: InputDecoration(labelText: label),
                            validator: (v) => v == null ||
                                    v.trim().isEmpty ||
                                    (c == number && v.length < 5)
                                ? 'Periksa $label.'
                                : null),
                    ] else ...[
                      Text(
                          'Pendapatan tersedia ${formatRupiah(widget.available)}. Dana masuk ke dompet pribadi Anda.'),
                      RupiahField(
                          controller: amount,
                          label: 'Jumlah yang dipindahkan',
                          maximum: widget.available.clamp(0, 1000000000),
                          enabled: !submitted),
                    ],
                    TextFormField(
                        controller: pin,
                        enabled: !busy,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6)
                        ],
                        decoration:
                            const InputDecoration(labelText: 'PIN 6 angka'),
                        validator: (v) =>
                            v?.length == 6 ? null : 'Masukkan 6 angka.'),
                    if (error != null) FinanceMessage(error!, error: true),
                  ]))),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Tutup')),
            FilledButton(
                onPressed: busy ? null : submit,
                child: Text(bank ? 'Simpan rekening' : 'Pindahkan ke dompet'))
          ],
        ));
  }
}
