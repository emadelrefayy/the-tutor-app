import '../errors/app_failure.dart';
import 'strings.dart';

/// Turns a failure into words a student can act on.
String failureText(Object? error) {
  if (error is AppFailure) {
    switch (error.code) {
      case FailureCode.invalidCredentials:
        return Strings.errorInvalidCredentials;
      case FailureCode.locked:
        return Strings.errorLocked;
      case FailureCode.ambiguousIdentity:
        return Strings.errorAmbiguous;
      case FailureCode.network:
        return Strings.errorNetwork;
      case FailureCode.notConfigured:
        return Strings.errorNotConfigured;
      case FailureCode.unauthenticated:
        return Strings.errorInvalidCredentials;
      case FailureCode.notAllowed:
        return Strings.errorWrongKey;
      case FailureCode.nameTooShort:
        return Strings.accountNameShort;
      case FailureCode.nameTaken:
        return Strings.accountNameTaken;
      case FailureCode.nameInvalid:
        return Strings.accountNameLetters;
      case FailureCode.rateLimited:
      case FailureCode.server:
      case FailureCode.unknown:
        return Strings.errorServer;
    }
  }
  return Strings.errorServer;
}
