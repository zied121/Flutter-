/// The signed-in account. Health databases are opened for this id.
class AppSession {
  static int? userId;
}

int get signedInUserId {
  final id = AppSession.userId;
  if (id == null) {
    throw StateError('Aucun compte connecté');
  }
  return id;
}
