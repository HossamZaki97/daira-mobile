import '../api/api_client.dart';
import '../models/account.dart';
import '../models/activity.dart';
import '../models/app_settings.dart';
import '../models/circle.dart';
import '../models/contacts.dart';
import '../models/json.dart';

/// Start-up configuration and content pages (no sign-in needed).
class AppRepository {
  const AppRepository(this._api);
  final ApiClient _api;

  Future<AppSettings> config() async => AppSettings.fromJson(await _api.get('/app/config', auth: false));

  Future<ContentPage> content(String slug) async =>
      ContentPage.fromJson(await _api.get('/app/content/$slug', auth: false));
}

/// Sign-up, sign-in and email flows.
class AuthRepository {
  const AuthRepository(this._api);
  final ApiClient _api;

  Future<Session> login(String email, String password) async {
    final data = await _api.post('/auth/login', body: {'email': email, 'password': password}, auth: false);
    return _api.startSession(data);
  }

  /// Always answers "confirmation required" — the email decides what happens next.
  Future<void> signup({
    required String name,
    required String email,
    required String password,
    required String lang,
    String? phone,
    String? country,
  }) => _api.post(
    '/auth/signup',
    body: {
      'name': name,
      'email': email,
      'password': password,
      'lang': lang,
      if (phone != null && phone.trim().isNotEmpty) ...{'phone': phone.trim(), 'country': ?country},
    },
    auth: false,
  );

  /// Confirms the email with the 8-digit code. Does not sign in.
  Future<void> verifyCode(String email, String code) =>
      _api.post('/auth/email/verify', body: {'email': email, 'code': code}, auth: false);

  Future<void> resendConfirmation(String email) =>
      _api.post('/auth/email/resend', body: {'email': email}, auth: false);

  Future<void> forgotPassword(String email) => _api.post('/auth/password/forgot', body: {'email': email}, auth: false);

  Future<void> logout() => _api.logout();
}

/// The signed-in account.
class AccountRepository {
  const AccountRepository(this._api);
  final ApiClient _api;

  Future<Profile> me() async {
    final profile = Profile.fromJson(await _api.get('/me'));
    await _api.updateProfile(profile);
    return profile;
  }

  Future<Profile> update({String? name, String? lang, bool? autoJoin}) async {
    final profile = Profile.fromJson(
      await _api.patch('/me', body: {
        if (name != null) 'name': name,
        if (lang != null) 'lang': lang,
        if (autoJoin != null) 'auto_join': autoJoin,
      }),
    );
    await _api.updateProfile(profile);
    return profile;
  }

  Future<void> changePassword(String current, String next) =>
      _api.post('/me/password', body: {'current_password': current, 'new_password': next});

  /// In an active circle the server first answers `active_membership` (role and circle names in the
  /// error details); after the person confirms, [confirmActive] deletes anyway.
  Future<void> deleteAccount(String password, {bool confirmActive = false}) async {
    await _api.delete('/me', body: {'password': password, if (confirmActive) 'confirm_active': true});
    await _api.endSession();
  }

  Future<List<DeviceSession>> sessions() async =>
      [for (final s in (await _api.get('/me/sessions')).list('sessions')) DeviceSession.fromJson(s)];

  /// [id] = a session id, or `others` for every session except this one.
  Future<int> endSession(String id) async => (await _api.delete('/me/sessions/$id')).integer('ended');

  Future<String> registerDevice({required String token, required String platform, required String lang}) async =>
      (await _api.post('/me/devices', body: {'token': token, 'platform': platform, 'lang': lang})).str('id');

  Future<void> forgetDevice(String id) => _api.delete('/me/devices/$id');

  /// After a store purchase or «Restore purchases»: Odoo checks it with the store, then the profile
  /// is reloaded so every screen sees Pro. [storeRef] is the purchase token (Google Play) or the
  /// transaction id (App Store).
  Future<Profile> registerPurchase({required String platform, required String productId, required String storeRef}) async {
    await _api.post('/me/subscriptions', body: {
      'platform': platform,
      'product_id': productId,
      if (platform == 'ios') 'transaction_id': storeRef else 'purchase_token': storeRef,
    });
    return me();
  }

  Future<HomeData> home() async => HomeData.fromJson(await _api.get('/home'));
}

enum CircleFilter { active, draft, completed }

/// Circles, payments and invitations. Every money command takes a [commandId]
/// (see [newCommandId]) — reuse it when retrying the same action.
class CirclesRepository {
  const CirclesRepository(this._api);
  final ApiClient _api;

  Future<List<CircleSummary>> list([CircleFilter? filter]) async {
    final data = await _api.get('/circles', query: filter == null ? null : {'status': filter.name});
    return [for (final c in data.list('circles')) CircleSummary.fromJson(c)];
  }

  Future<Circle> get(String id) async => Circle.fromJson(await _api.get('/circles/$id'));

  /// Saves a plan as draft, or activates it right away with `activate: true` in [plan].
  Future<Circle> create(Json plan, String commandId) async =>
      Circle.fromJson(await _api.post('/circles', body: plan, idempotencyKey: commandId));

  Future<Circle> updateDraft(String id, Json plan, String commandId) async =>
      Circle.fromJson(await _api.patch('/circles/$id', body: plan, idempotencyKey: commandId));

  Future<Circle> activate(String id, int version, String commandId) async => Circle.fromJson(
    await _api.post('/circles/$id/activate', body: {'version': version}, idempotencyKey: commandId),
  );

  /// Organizer: a new draft with the same members, amount and schedule, from a finished circle.
  Future<Circle> repeat(String id, String commandId) async =>
      Circle.fromJson(await _api.post('/circles/$id/repeat', body: const {}, idempotencyKey: commandId));

  /// Where a member receives money; empty [kind] and [value] clear it.
  Future<void> setPayout(String circleId, String memberId, {required String kind, required String value}) =>
      _api.patch('/circles/$circleId/members/$memberId/payout', body: {'kind': kind, 'value': value});

  /// Payer: a photo of the transfer, already compressed by the app (JPEG, base64).
  Future<void> attachProof(String circleId, String obligationId, String base64Jpeg) =>
      _api.post('/circles/$circleId/obligations/$obligationId/proof', body: {'image': base64Jpeg});

  /// Payer or organizer: the photo as base64.
  Future<String> readProof(String circleId, String obligationId) async =>
      (await _api.get('/circles/$circleId/obligations/$obligationId/proof')).str('image');

  Future<void> removeProof(String circleId, String obligationId) =>
      _api.delete('/circles/$circleId/obligations/$obligationId/proof');

  /// Organizer: delete a draft (never a started circle).
  Future<void> deleteDraft(String id) => _api.delete('/circles/$id');

  Future<Paged<CircleEvent>> events(String id, {String? cursor, int limit = 30}) async {
    final data = await _api.get(
      '/circles/$id/events',
      query: {'limit': '$limit', if (cursor != null) 'cursor': cursor},
    );
    return Paged([for (final e in data.list('events')) CircleEvent.fromJson(e)], nextCursor: data.strOrNull('next_cursor'));
  }

  /// Member: «دفعت القسط».
  Future<Circle> reportPayment(String circleId, Obligation o, String commandId) =>
      _obligation(circleId, o, 'report', commandId);

  /// Organizer: «وصلني».
  Future<Circle> approvePayment(String circleId, Obligation o, String commandId) =>
      _obligation(circleId, o, 'approve', commandId);

  /// Organizer: «لم يصلني» — [reason] is required.
  Future<Circle> rejectPayment(String circleId, Obligation o, String reason, String commandId) =>
      _obligation(circleId, o, 'reject', commandId, reason: reason);

  /// Organizer: «سلّمت المبلغ».
  Future<Circle> reportPayout(String circleId, int round, String commandId, {String? note}) async => Circle.fromJson(
    await _api.post(
      '/circles/$circleId/rounds/$round/payout',
      body: {if (note != null && note.isNotEmpty) 'note': note},
      idempotencyKey: commandId,
    ),
  );

  /// Recipient: «استلمت» — closes the round.
  Future<Circle> confirmReceipt(String circleId, int round, String commandId) async => Circle.fromJson(
    await _api.post('/circles/$circleId/rounds/$round/receipt', idempotencyKey: commandId),
  );

  // ------------------------------------------------------------ organizer (1.1)
  /// Organizer: «تسجيل الدفع» for one or more installments.
  Future<Circle> recordPayments(String circleId, List<Obligation> items, String commandId,
          {PaymentMethod? method, String? note}) async =>
      Circle.fromJson(
        await _api.post(
          '/circles/$circleId/payments/record',
          body: {
            'obligations': [for (final o in items) {'id': o.id, 'version': o.version}],
            if (method != null) 'method': method.name,
            if (note != null && note.isNotEmpty) 'note': note,
          },
          idempotencyKey: commandId,
        ),
      );

  Future<Circle> undoPayment(String circleId, Obligation o, String commandId) =>
      _obligation(circleId, o, 'undo', commandId);

  Future<Circle> _round(String circleId, int round, String path, String commandId, [Json? body]) async =>
      Circle.fromJson(await _api.post('/circles/$circleId/rounds/$round/$path', body: body ?? {}, idempotencyKey: commandId));

  Future<Circle> undoPayout(String circleId, int round, String commandId) => _round(circleId, round, 'payout/undo', commandId);

  /// Organizer records the receipt for the recipient.
  Future<Circle> markReceived(String circleId, int round, String commandId) => _round(circleId, round, 'received', commandId);

  Future<Circle> undoReceipt(String circleId, int round, String commandId) => _round(circleId, round, 'receipt/undo', commandId);

  /// Recipient: «لم أستلم» on a receipt the organizer recorded.
  Future<Circle> disputeReceipt(String circleId, int round, String commandId) =>
      _round(circleId, round, 'receipt/dispute', commandId);

  /// New recipients (member ids) for every round after the current one.
  Future<Circle> reorder(String circleId, List<String> order, String commandId) async => Circle.fromJson(
    await _api.post('/circles/$circleId/order', body: {'order': order}, idempotencyKey: commandId),
  );

  Future<Circle> remind(String circleId, String commandId) async =>
      Circle.fromJson(await _api.post('/circles/$circleId/remind', body: {}, idempotencyKey: commandId));

  Future<Circle> reminderSettings(String circleId, {required int before, required bool onDue, required bool overdue,
          required String commandId}) async =>
      Circle.fromJson(
        await _api.patch(
          '/circles/$circleId/reminders',
          body: {'before': before, 'on_due': onDue, 'overdue': overdue},
          idempotencyKey: commandId,
        ),
      );

  Future<Circle> mute(String circleId, bool muted, String commandId) async =>
      Circle.fromJson(await _api.post('/circles/$circleId/mute', body: {'muted': muted}, idempotencyKey: commandId));

  Future<Circle> _obligation(String circleId, Obligation o, String action, String commandId, {String? reason}) async =>
      Circle.fromJson(
        await _api.post(
          '/circles/$circleId/obligations/${o.id}/$action',
          body: {'version': o.version, if (reason != null) 'reason': reason},
          idempotencyKey: commandId,
        ),
      );

  // ------------------------------------------------------------ invitations
  Future<List<Invitation>> invitations(String circleId) async =>
      [for (final i in (await _api.get('/circles/$circleId/invitations')).list('invitations')) Invitation.fromJson(i)];

  /// The returned [Invitation.code] is shown only now; the server keeps a hash.
  Future<Invitation> invite(String circleId, String memberId) async =>
      Invitation.fromJson(await _api.post('/circles/$circleId/members/$memberId/invitation'));

  Future<void> revokeInvitation(String invitationId) => _api.delete('/invitations/$invitationId');

  Future<InvitationPreview> previewInvitation(String code) async =>
      InvitationPreview.fromJson(await _api.post('/invitations/preview', body: {'code': code}));

  /// Returns the joined circle id.
  Future<String> acceptInvitation(String code, String invitationId, String commandId) async => (await _api.post(
    '/invitations/accept',
    body: {'code': code, 'invitation_id': invitationId},
    idempotencyKey: commandId,
  )).str('circle_id');
}

class NotificationsRepository {
  const NotificationsRepository(this._api);
  final ApiClient _api;

  Future<Paged<AppNotification>> page({String? cursor, int limit = 30}) async {
    final data = await _api.get('/notifications', query: {'limit': '$limit', if (cursor != null) 'cursor': cursor});
    return Paged(
      [for (final n in data.list('notifications')) AppNotification.fromJson(n)],
      nextCursor: data.strOrNull('next_cursor'),
      unread: data.integer('unread'),
    );
  }

  Future<int> unreadCount() async => (await _api.get('/notifications/unread-count')).integer('unread');

  /// Marks [ids] read, or everything when [ids] is null. Returns the unread count.
  Future<int> markRead([List<String>? ids]) async => (await _api.post(
    '/notifications/read',
    body: ids == null ? {'all': true} : {'ids': ids},
  )).integer('unread');
}

/// The organizer's contacts and the links between contacts and accounts (1.1).
class ContactsRepository {
  const ContactsRepository(this._api);
  final ApiClient _api;

  Future<List<Contact>> list({String? query}) async => [
    for (final c in (await _api.get('/contacts', query: {if (query != null && query.isNotEmpty) 'q': query})).list('contacts'))
      Contact.fromJson(c),
  ];

  Future<Contact> get(String id) async => Contact.fromJson(await _api.get('/contacts/$id'));

  Future<Contact> create(String name, {String? phone, String? country}) async => Contact.fromJson(
    await _api.post('/contacts', body: {'name': name, if (phone != null) 'phone': phone, 'country': ?country}),
  );

  /// A new name also applies to every open circle of this contact. With
  /// [country] the phone is stored in international form.
  Future<Contact> update(String id, {String? name, String? phone, String? country}) async => Contact.fromJson(
    await _api.patch('/contacts/$id', body: {
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      'country': ?country,
    }),
  );

  Future<void> delete(String id) => _api.delete('/contacts/$id');

  /// [id] and [into] are the same person: [id] disappears into [into].
  Future<Contact> merge(String id, String into) async =>
      Contact.fromJson(await _api.post('/contacts/$id/merge', body: {'into': into}));

  /// Asks the owner of [accountCode] to accept being this contact.
  Future<Contact> link(String id, String accountCode) async =>
      Contact.fromJson(await _api.post('/contacts/$id/link', body: {'account_code': accountCode}));

  /// Links by phone: a confirmed Daira account is asked to accept; otherwise
  /// [PhoneLink.onDaira] is false and the person can be invited on WhatsApp.
  Future<PhoneLink> linkByPhone(String id, String phone, String country) async {
    final data = await _api.post('/contacts/$id/link', body: {'phone': phone, 'country': country});
    return PhoneLink(Contact.fromJson(data), onDaira: data['on_daira'] == true, appUrl: data.strOrNull('app_url'));
  }

  Future<Contact> unlink(String id) async => Contact.fromJson(await _api.delete('/contacts/$id/link'));

  Future<LinksOverview> links() async => LinksOverview.fromJson(await _api.get('/links'));

  Future<void> answer(String requestId, {required bool accept}) =>
      _api.post('/links/$requestId/${accept ? 'accept' : 'decline'}');

  /// «هذا ليس أنا»: remove a link an organizer made to my account.
  Future<void> leave(String contactId) => _api.post('/links/contacts/$contactId/leave');
}
