Feature: Check for theme updates

  Scenario: Check for theme updates with no updates available
    Given a WP install

    And these installed themes:
      """
      twentytwelve --force
      """
    # Ignore warnings if theme versions in trunk are newer than what's in the directory.
    # This is only a temporary situation before an impending release.
    And I try `wp theme update --all`
    And I run `wp theme check-update --all`
    Then STDOUT should contain:
      """
      Success: All themes are up to date.
      """

    When I run `wp theme check-update twentytwelve`
    Then STDOUT should contain:
      """
      Success: All themes are up to date.
      """

  Scenario: Check for theme updates should throw an error unless --all given
    Given a WP install

    When I try `wp theme check-update`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more themes, or use --all.
      """
    And STDOUT should be empty

  Scenario: Check for specific theme updates
    Given a WP install

    When I run `wp theme install twentyfourteen --version=1.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme install twentytwelve --force`
    Then STDOUT should not be empty

    When I run `wp theme check-update twentyfourteen --format=csv`
    Then STDOUT should contain:
      """
      twentyfourteen,inactive,1.0,
      """

  Scenario: Check for all theme updates with --all flag
    Given a WP install

    When I run `wp theme install twentyfourteen --version=1.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme check-update --all --format=csv`
    Then STDOUT should contain:
      """
      twentyfourteen,inactive,1.0,
      """

  Scenario: Check for theme updates in different output formats
    Given a WP install

    When I run `wp theme install twentyfourteen --version=1.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme check-update twentyfourteen --format=json`
    Then STDOUT should be JSON containing:
      """
      [{"name":"twentyfourteen","status":"inactive","version":"1.0"}]
      """

    When I run `wp theme check-update twentyfourteen --format=csv`
    Then STDOUT should contain:
      """
      name,status,version,update_version
      """
    And STDOUT should contain:
      """
      twentyfourteen,inactive,1.0
      """

  Scenario: Check for theme updates with custom fields
    Given a WP install

    When I run `wp theme install twentyfourteen --version=1.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme check-update twentyfourteen --fields=name,version`
    Then STDOUT should be a table containing rows:
      | name           | version |
      | twentyfourteen | 1.0     |

  Scenario: Check for invalid theme should error
    Given a WP install

    When I try `wp theme check-update invalid-theme-name`
    Then the return code should be 1
    And STDERR should contain:
      """
      Warning: The 'invalid-theme-name' theme could not be found.
      """
    And STDERR should contain:
      """
      Error: No themes checked.
      """
    And STDOUT should be empty

  Scenario: Check for updates with a mix of valid and invalid themes
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1 --force
      """

    When I try `wp theme check-update twentytwelve invalid-theme-name --format=csv`
    Then the return code should be 1
    And STDOUT should contain:
      """
      twentytwelve,inactive,1.1,
      """
    And STDERR should contain:
      """
      Warning: The 'invalid-theme-name' theme could not be found.
      """
    And STDERR should contain:
      """
      Error: Only checked 1 of 2 themes.
      """

  Scenario: Error when both --minor and --patch are provided
    Given a WP install

    When I try `wp theme check-update --patch --minor --all`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: --minor and --patch cannot be used together.
      """
    And STDOUT should be empty

  Scenario: Check for theme patch updates
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1 --force
      """

    When I run `wp theme check-update twentytwelve --patch --format=csv`
    Then STDOUT should contain:
      """
      twentytwelve,inactive,1.1,1.1.1
      """

  Scenario: Check for theme patch updates when only newer minor or major releases are available
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1.1 --force
      """

    When I run `wp theme check-update twentytwelve --patch`
    Then STDOUT should be:
      """
      Success: No patch updates available.
      """

  Scenario: Check for theme minor updates
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=3.0 --force
      """

    When I run `wp theme check-update twentytwelve --minor --format=csv`
    Then STDOUT should contain:
      """
      twentytwelve,inactive,3.0,3.9
      """

  Scenario: Check for theme minor updates when only a newer major release is available
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=3.9 --force
      """

    When I run `wp theme check-update twentytwelve --minor`
    Then STDOUT should be:
      """
      Success: No minor or patch updates available.
      """

  Scenario: Count themes with available updates
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1 --force
      """

    When I run `wp theme check-update twentytwelve --patch --format=count`
    Then STDOUT should be:
      """
      1
      """

  Scenario: Print an empty result in non-table formats when no theme updates are available
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1.1 --force
      """

    When I run `wp theme check-update twentytwelve --patch --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp theme check-update twentytwelve --patch --format=json`
    Then STDOUT should be:
      """
      []
      """

  @require-wp-4.5
  Scenario: Print an empty result in non-table formats when --all finds no themes
    Given a WP install
    And an empty {THEME_DIR} directory

    When I run `wp theme check-update --all --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp theme check-update --all --format=json`
    Then STDOUT should be:
      """
      []
      """

    When I run `wp theme check-update --all`
    Then STDOUT should be:
      """
      Success: No themes installed.
      """
