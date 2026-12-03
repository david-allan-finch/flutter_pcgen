// A report-only hook: loaders call [LoadDropReport.drop] for data they read
// but do not use, so the compatibility check (test/compat) can count it per
// source. The app never sets a listener, so a call does nothing. It does not
// change what is loaded or how.

/// Called with a kind (e.g. 'KIT token') and a detail (e.g. the token name).
typedef LoadDropListener = void Function(String kind, String detail);

class LoadDropReport {
  LoadDropReport._();

  /// Set only by the compatibility check; null in the app.
  static LoadDropListener? listener;

  static void drop(String kind, String detail) => listener?.call(kind, detail);

  /// Set only by the compatibility check: things the loaders made that Java
  /// also makes (e.g. '.COPY made'), counted apart from the drops.
  static LoadDropListener? madeListener;

  static void made(String kind, String detail) => madeListener?.call(kind, detail);
}

/// The token name of a `NAME:value` field, for a drop report.
String dropTokenName(String field) {
  final i = field.indexOf(':');
  return (i < 0 ? field : field.substring(0, i)).trim();
}
