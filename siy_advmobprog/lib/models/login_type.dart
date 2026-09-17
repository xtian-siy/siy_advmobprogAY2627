enum LoginType { dummyJson, firebase }

extension LoginTypeDetails on LoginType {
  String get storageValue => name;

  String get label => switch (this) { //a choice for user if dummy json or firebase login
    LoginType.dummyJson => 'DummyJSON',
    LoginType.firebase => 'Firebase',
  };

  String get identifierLabel => switch (this) {
    LoginType.dummyJson => 'Username',
    LoginType.firebase => 'Email address',
  };

  static LoginType fromStorage(String? value) {
    return LoginType.values.firstWhere(
      (type) => type.storageValue == value,
      orElse: () => LoginType.dummyJson,
    );
  }
}
