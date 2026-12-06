import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/circle.dart';
import '../../core/providers.dart';
import '../../design/design.dart';
import '../../l10n/messages.dart';
import '../common.dart';
import '../state.dart';
import 'payments.dart' show runCircleAction;

// 1.4: where members receive money, and a photo of a transfer as proof.
// Money still moves outside Daira; these only help people pay the right
// account and help the organizer confirm a payment.

const payoutKinds = ['instapay', 'wallet', 'iban', 'other'];

String payoutKindLabel(AppLocalizations t, String kind) => switch (kind) {
  'instapay' => t.payoutInstapay,
  'wallet' => t.payoutWallet,
  'iban' => t.payoutIban,
  _ => t.payoutOther,
};

/// «InstaPay · name@instapay» with a copy button. Shown to whoever pays this member.
class PayoutDetails extends StatelessWidget {
  const PayoutDetails({required this.title, required this.kind, required this.value, super.key});
  final String title;
  final String kind;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.md, Space.sm, Space.xs, Space.sm),
      decoration: BoxDecoration(color: colors.surfaceSunken, borderRadius: BorderRadius.circular(Radii.md)),
      child: Row(
        children: [
          Icon(AppIcons.bank, size: 20, color: colors.textMuted),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$title · ${payoutKindLabel(t, kind)}', style: context.text.bodySmall),
                // Account numbers and handles read left to right in Arabic too.
                Text(value, textDirection: TextDirection.ltr, style: context.text.titleSmall),
              ],
            ),
          ),
          IconButton(
            icon: Icon(AppIcons.copy, size: 20, color: colors.primary),
            tooltip: t.copy,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              showToast(context, t.copied, tone: Tone.success);
            },
          ),
        ],
      ),
    );
  }
}

/// A member writes where they receive money (the organizer collects, recipients get paid).
class PayoutSheet extends ConsumerStatefulWidget {
  const PayoutSheet({required this.circle, required this.member, super.key});
  final Circle circle;
  final Member member;

  @override
  ConsumerState<PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends ConsumerState<PayoutSheet> {
  late String _kind = widget.member.payoutKind ?? 'instapay';
  late final _value = TextEditingController(text: widget.member.payoutValue ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _save({bool clear = false}) async {
    final t = context.l10n;
    final value = _value.text.trim();
    if (!clear && (value.length < 3 || value.length > 64)) {
      setState(() => _error = t.payoutValueInvalid);
      return;
    }
    setState(() => _busy = true);
    final done = await runCircleAction(
      context,
      () => ref
          .read(circleProvider(widget.circle.id).notifier)
          .setPayout(widget.member.id, kind: clear ? '' : _kind, value: clear ? '' : value),
      done: clear ? t.payoutRemoved : t.payoutSaved,
    );
    if (!mounted) return;
    if (done) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final saved = widget.member.payoutValue != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.payoutDetails, style: context.text.titleLarge),
        const SizedBox(height: Space.xs),
        Text(
          widget.circle.isOrganizer ? t.payoutDetailsOrganizerBody : t.payoutDetailsMemberBody,
          style: context.text.bodyMedium?.copyWith(color: context.colors.textMuted),
        ),
        const SizedBox(height: Space.lg),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final kind in payoutKinds)
              ChoiceChip(
                label: Text(payoutKindLabel(t, kind)),
                selected: _kind == kind,
                onSelected: (_) => setState(() => _kind = kind),
              ),
          ],
        ),
        const SizedBox(height: Space.md),
        AppTextField(
          label: switch (_kind) {
            'instapay' => t.payoutInstapayHint,
            'wallet' => t.payoutWalletHint,
            'iban' => t.payoutIbanHint,
            _ => t.payoutOtherHint,
          },
          controller: _value,
          errorText: _error,
          maxLength: 64,
          textDirection: _kind == 'other' ? null : TextDirection.ltr,
          keyboardType: _kind == 'wallet' ? TextInputType.phone : TextInputType.text,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: Space.xs),
        Text(t.payoutPrivacy, style: context.text.bodySmall),
        const SizedBox(height: Space.md),
        AppButton(label: t.save, loading: _busy, onPressed: _save),
        if (saved) ...[
          const SizedBox(height: Space.xxs),
          Center(child: AppButton.text(label: t.payoutRemove, onPressed: _busy ? null : () => _save(clear: true))),
        ],
      ],
    );
  }
}

/// Picks a photo and makes it small enough for the server (under 1 MB).
/// Returns base64, or null when the person cancels.
Future<String?> pickProofPhoto(BuildContext context) async {
  final t = context.l10n;
  final source = await showAppSheet<ImageSource>(
    context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.proofAttach, style: context.text.titleLarge),
        const SizedBox(height: Space.xs),
        Text(t.proofAttachBody, style: context.text.bodyMedium?.copyWith(color: context.colors.textMuted)),
        const SizedBox(height: Space.lg),
        AppButton.secondary(
          label: t.proofFromGallery,
          icon: AppIcons.document,
          onPressed: () => Navigator.pop(context, ImageSource.gallery),
        ),
        const SizedBox(height: Space.sm),
        AppButton.secondary(
          label: t.proofFromCamera,
          icon: AppIcons.scan,
          onPressed: () => Navigator.pop(context, ImageSource.camera),
        ),
      ],
    ),
  );
  if (source == null) return null;
  final picker = ImagePicker();
  // A receipt stays readable at 1600 px; a second, smaller try covers huge screenshots.
  for (final (side, quality) in const [(1600.0, 75), (1100.0, 55)]) {
    final file = await picker.pickImage(source: source, maxWidth: side, maxHeight: side, imageQuality: quality);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length <= 950000) return base64Encode(bytes);
    if (source == ImageSource.camera) break;
  }
  throw const ProofTooLarge();
}

class ProofTooLarge implements Exception {
  const ProofTooLarge();
}

/// The payer's proof line under «دفعت القسط»: attach, see, change or remove.
class MyProof extends ConsumerStatefulWidget {
  const MyProof({required this.circleId, required this.obligation, super.key});
  final String circleId;
  final Obligation obligation;

  @override
  ConsumerState<MyProof> createState() => _MyProofState();
}

class _MyProofState extends ConsumerState<MyProof> {
  bool _busy = false;

  Future<void> _attach() async {
    final t = context.l10n;
    String? image;
    try {
      image = await pickProofPhoto(context);
    } on ProofTooLarge {
      if (mounted) showToast(context, t.proofTooLarge, tone: Tone.danger);
      return;
    } catch (_) {
      if (mounted) showToast(context, t.proofPickFailed, tone: Tone.danger);
      return;
    }
    if (image == null || !mounted) return;
    setState(() => _busy = true);
    await runCircleAction(
      context,
      () => ref.read(circleProvider(widget.circleId).notifier).attachProof(widget.obligation, image!),
      done: t.proofAttached,
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _remove() async {
    final t = context.l10n;
    final ok = await confirmDialog(context, title: t.proofRemoveTitle, body: t.proofRemoveBody, confirm: t.proofRemove, danger: true);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await runCircleAction(
      context,
      () => ref.read(circleProvider(widget.circleId).notifier).removeProof(widget.obligation),
      done: t.proofRemoved,
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.colors;
    if (_busy) {
      return const Padding(padding: EdgeInsets.all(Space.sm), child: Center(child: RingLoader(size: 22)));
    }
    if (!widget.obligation.hasProof) {
      return AppButton.text(label: t.proofAttachOptional, icon: AppIcons.link, onPressed: _attach);
    }
    return Row(
      children: [
        Icon(AppIcons.confirmed, size: 18, color: colors.success),
        const SizedBox(width: Space.xs),
        Expanded(child: Text(t.proofAttachedLabel, style: context.text.bodyMedium)),
        TextButton(
          onPressed: () => showProof(context, circleId: widget.circleId, obligation: widget.obligation),
          child: Text(t.proofView),
        ),
        IconButton(
          icon: Icon(AppIcons.more, color: colors.textMuted),
          tooltip: t.proofOptions,
          onPressed: () async {
            final action = await showAppSheet<String>(
              context,
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton.secondary(label: t.proofChange, icon: AppIcons.edit, onPressed: () => Navigator.pop(context, 'change')),
                  const SizedBox(height: Space.sm),
                  AppButton(
                    kind: ButtonKind.danger,
                    label: t.proofRemove,
                    icon: AppIcons.delete,
                    onPressed: () => Navigator.pop(context, 'remove'),
                  ),
                ],
              ),
            );
            if (!mounted) return;
            if (action == 'change') await _attach();
            if (action == 'remove') await _remove();
          },
        ),
      ],
    );
  }
}

/// «صورة التحويل» for the organizer, on a reported or paid installment.
class ProofButton extends StatelessWidget {
  const ProofButton({required this.circleId, required this.obligation, super.key});
  final String circleId;
  final Obligation obligation;

  @override
  Widget build(BuildContext context) => AppButton.text(
    label: context.l10n.proofView,
    icon: AppIcons.document,
    onPressed: () => showProof(context, circleId: circleId, obligation: obligation),
  );
}

/// Opens the photo full width; pinch to zoom.
Future<void> showProof(BuildContext context, {required String circleId, required Obligation obligation}) =>
    showAppSheet<void>(context, builder: (_) => _ProofView(circleId: circleId, obligation: obligation));

class _ProofView extends ConsumerStatefulWidget {
  const _ProofView({required this.circleId, required this.obligation});
  final String circleId;
  final Obligation obligation;

  @override
  ConsumerState<_ProofView> createState() => _ProofViewState();
}

class _ProofViewState extends ConsumerState<_ProofView> {
  late final Future<Uint8List> _image = ref
      .read(circlesRepositoryProvider)
      .readProof(widget.circleId, widget.obligation.id)
      .then(base64Decode);

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.proofTitle(widget.obligation.member), style: context.text.titleLarge),
        const SizedBox(height: Space.md),
        FutureBuilder<Uint8List>(
          future: _image,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(Space.lg),
                child: Text(t.error(snapshot.error!), textAlign: TextAlign.center),
              );
            }
            if (!snapshot.hasData) {
              return const SizedBox(height: 240, child: Center(child: RingLoader(size: 32)));
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(Radii.md),
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.memory(snapshot.data!, fit: BoxFit.contain, semanticLabel: t.proofTitle(widget.obligation.member)),
              ),
            );
          },
        ),
        const SizedBox(height: Space.xs),
        Text(t.proofNote, style: context.text.bodySmall),
        const SizedBox(height: Space.xs),
        AppButton.text(label: t.close, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
