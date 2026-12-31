/// An instance adopted before the test begins (Testing Specification §6.2).
library;

import 'package:cerberus_ui/core/config/instance_address.dart';
import 'package:cerberus_ui/core/config/instance_config.dart';
import 'package:flutter_riverpod/misc.dart';

/// Starts `instanceConfigProvider` at [address], as it stands once an address
/// adopted on an earlier run has been restored — so a test of anything behind
/// the adopted instance need not run UC-01 first. The controller is the real
/// one in every other respect.
Override adoptedInstance([String address = 'https://vault.example']) =>
    instanceConfigProvider.overrideWith(() => _AdoptedInstance(address));

class _AdoptedInstance extends InstanceConfigController {
  _AdoptedInstance(this._address);

  final String _address;

  @override
  InstanceAddress? build() =>
      InstanceAddress.parse(_address, allowPlainHttp: true).address;
}
