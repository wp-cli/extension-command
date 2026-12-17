Feature: Check for plugin updates

  @require-wp-5.2
  Scenario: Check for plugin updates with no updates available
    Given a WP install

    # In case Akismet has a newer release than the bundled version
    When I run `wp plugin update --all`
    And I run `wp plugin install wordpress-importer --activate`
    Then STDOUT should not be empty

    When I run `wp plugin check-update --all`
    Then STDOUT should contain:
      """
      Success: All plugins are up to date.
      """

    When I run `wp plugin check-update wordpress-importer`
    Then STDOUT should contain:
      """
      Success: All plugins are up to date.
      """

  Scenario: Check for plugin updates should throw an error unless --all given
    Given a WP install

    When I try `wp plugin check-update`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more plugins, or use --all.
      """
    And STDOUT should be empty

  @require-wp-5.2
  Scenario: Check for specific plugin updates
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5`
    Then STDOUT should not be empty

    When I run `wp plugin check-update wordpress-importer --format=csv`
    Then STDOUT should contain:
      """
      wordpress-importer,inactive,0.5,
      """

  @require-wp-5.2
  Scenario: Check for all plugin updates with --all flag
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --activate`
    Then STDOUT should not be empty

    When I run `wp plugin check-update --all --format=csv`
    Then STDOUT should contain:
      """
      wordpress-importer,active,0.5,
      """

  @require-wp-5.2
  Scenario: Check for plugin updates in different output formats
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5`
    Then STDOUT should not be empty

    When I run `wp plugin check-update wordpress-importer --format=json`
    Then STDOUT should be JSON containing:
      """
      [{"name":"wordpress-importer","status":"inactive","version":"0.5"}]
      """

    When I run `wp plugin check-update wordpress-importer --format=csv`
    Then STDOUT should contain:
      """
      name,status,version,update_version
      """
    And STDOUT should contain:
      """
      wordpress-importer,inactive,0.5
      """

  @require-wp-5.2
  Scenario: Check for plugin updates with custom fields
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5`
    Then STDOUT should not be empty

    When I run `wp plugin check-update wordpress-importer --fields=name,version`
    Then STDOUT should be a table containing rows:
      | name               | version |
      | wordpress-importer | 0.5     |

  Scenario: Check for invalid plugin should error
    Given a WP install

    When I try `wp plugin check-update invalid-plugin-name`
    Then the return code should be 1
    And STDERR should contain:
      """
      Warning: The 'invalid-plugin-name' plugin could not be found.
      """
    And STDERR should contain:
      """
      Error: No plugins checked.
      """
    And STDOUT should be empty

  @require-wp-5.2
  Scenario: Check for updates with a mix of valid and invalid plugins
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """

    When I try `wp plugin check-update wordpress-importer invalid-plugin-name --format=csv`
    Then the return code should be 1
    And STDOUT should contain:
      """
      wordpress-importer,inactive,0.5,
      """
    And STDERR should contain:
      """
      Warning: The 'invalid-plugin-name' plugin could not be found.
      """
    And STDERR should contain:
      """
      Error: Only checked 1 of 2 plugins.
      """

  Scenario: Error when both --minor and --patch are provided
    Given a WP install

    When I try `wp plugin check-update --patch --minor --all`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: --minor and --patch cannot be used together.
      """
    And STDOUT should be empty

  @require-wp-5.2
  Scenario: Check for plugin patch updates
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """

    When I run `wp plugin check-update wordpress-importer --patch --format=csv`
    Then STDOUT should contain:
      """
      wordpress-importer,inactive,0.5,0.5.2
      """

  @require-wp-5.2
  Scenario: Check for plugin patch updates when only newer minor or major releases are available
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5.2 --force
      """

    When I run `wp plugin check-update wordpress-importer --patch`
    Then STDOUT should be:
      """
      Success: No patch updates available.
      """

    When I run `wp plugin check-update wordpress-importer --format=csv`
    Then STDOUT should contain:
      """
      wordpress-importer,inactive,0.5.2,
      """

  # Akismet currently requires WordPress 5.8
  @require-wp-5.8
  Scenario: Check for plugin minor updates
    Given a WP install
    And these installed plugins:
      """
      akismet --version=2.5.4 --force
      """

    When I run `wp plugin check-update akismet --minor --format=csv`
    Then STDOUT should contain:
      """
      akismet,inactive,2.5.4,2.6.1
      """

  # Akismet currently requires WordPress 5.8
  @require-wp-5.8
  Scenario: Check for plugin minor updates when only a newer major release is available
    Given a WP install
    And these installed plugins:
      """
      akismet --version=2.6.1 --force
      """

    When I run `wp plugin check-update akismet --minor`
    Then STDOUT should be:
      """
      Success: No minor or patch updates available.
      """

  @require-wp-5.2
  Scenario: Count plugins with available updates
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """

    When I run `wp plugin check-update wordpress-importer --format=count`
    Then STDOUT should be:
      """
      1
      """

    When I run `wp plugin check-update wordpress-importer --patch --format=count`
    Then STDOUT should be:
      """
      1
      """

  @require-wp-5.2
  Scenario: Print an empty result in non-table formats when no updates are available
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5.2 --force
      """

    When I run `wp plugin check-update wordpress-importer --patch --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp plugin check-update wordpress-importer --patch --format=json`
    Then STDOUT should be:
      """
      []
      """

  Scenario: Print an empty result in non-table formats when --all finds no plugins
    Given a WP install
    And an empty {PLUGIN_DIR} directory

    When I run `wp plugin check-update --all --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp plugin check-update --all --format=json`
    Then STDOUT should be:
      """
      []
      """

    When I run `wp plugin check-update --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """
