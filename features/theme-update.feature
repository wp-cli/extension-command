Feature: Update WordPress themes

  Scenario: Updating a theme with no version in the WordPress.org directory shouldn't delete the original theme
    Given a WP install

    And these installed themes:
      """
      twentytwelve --force
      """
    When I run `wp scaffold child-theme wpclitesttheme --parent_theme=twentytwelve`
    Then the wp-content/themes/wpclitesttheme directory should exist

    When I try `wp theme update wpclitesttheme --version=100.0.0`
    Then STDERR should contain:
      """
      Error: No themes installed
      """
    And the wp-content/themes/wpclitesttheme directory should exist

  Scenario: Install a theme, then update to a specific version of that theme
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install twentytwelve --version=3.0`
    Then STDOUT should not be empty

    When I run `wp theme update twentytwelve --version=4.0`
    Then STDOUT should not be empty

    When I run `wp theme list --fields=name,version`
    Then STDOUT should be a table containing rows:
      | name         | version   |
      | twentytwelve | 4.0       |

  @require-wp-5.5
  Scenario: Expose the files changed by a theme update via a hook
    Given a WP install
    And an empty wp-content/themes directory
    And a hook.php file:
      """
      <?php
      WP_CLI::add_hook(
          'theme_update_finished',
          static function ( $files ) {
              foreach ( $files as $file ) {
                  WP_CLI::log( 'Changed file: ' . $file );
              }
          }
      );
      """

    # WordPress normalizes file paths passed to wp_opcache_invalidate_file with forward slashes.
    When I run `wp eval "echo wp_normalize_path( get_theme_root() );"`
    Then save STDOUT as {NORMALIZED_THEME_DIR}

    When I run `wp theme install twentytwelve --version=3.0`
    Then STDOUT should not be empty

    When I run `wp theme update twentytwelve --require=hook.php`
    Then STDOUT should contain:
      """
      Changed file: {NORMALIZED_THEME_DIR}/twentytwelve/functions.php
      """

  Scenario: Not giving a slug on update should throw an error unless --all given
    Given a WP install
    And an empty {THEME_DIR} directory

    # No themes installed. Don't give an error if --all given for BC.
    When I run `wp theme update --all`
    Then STDOUT should be:
      """
      Success: No themes installed.
      """

    When I run `wp theme update --version=0.6 --all`
    Then STDOUT should be:
      """
      Success: No themes installed.
      """

    # One theme installed.
    Given these installed themes:
      """
      storefront --version=1.0.0
      """

    When I try `wp theme update`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more themes, or use --all.
      """
    And STDOUT should be empty

    When I run `wp theme update --all`
    Then STDOUT should contain:
      """
      Success: Updated
      """

    When I run the previous command again
    Then STDOUT should be:
      """
      Success: Theme already updated.
      """

    # Note: if given version then re-installs.
    When I run `wp theme update --version=1.0.2 --all`
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 themes.
      """

    When I run the previous command again
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 themes.
      """

    # Two themes installed.
    Given these installed themes:
      """
      twentytwelve --version=1.0 --force
      """

    When I run `wp theme update --all`
    Then STDOUT should contain:
      """
      Success: Updated
      """

    When I run the previous command again
    # BUG: Message should be in plural.
    Then STDOUT should be:
      """
      Success: Theme already updated.
      """

    # Using version with all rarely makes sense and should probably error and do nothing.
    When I try `wp theme update --version=1.0.3 --all`
    Then the return code should be 1
    And STDOUT should contain:
      """
      Success: Installed 1 of 1 themes.
      """
    And STDERR should be:
      """
      Error: Can't find the requested theme's version 1.0.3 in the WordPress.org theme repository (HTTP code 404).
      """

  Scenario: Error when both --minor and --patch are provided
    Given a WP install

    When I try `wp theme update --patch --minor --all`
    Then STDERR should be:
      """
      Error: --minor and --patch cannot be used together.
      """
    And the return code should be 1

  Scenario: Update a theme to its latest minor release
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=3.0 --force
      """

    When I run `wp theme update twentytwelve --minor`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 themes.
      """

    When I run `wp theme get twentytwelve --field=version`
    Then STDOUT should be:
      """
      3.9
      """

  Scenario: Update a theme to its latest patch release
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=1.1 --force
      """

    When I run `wp theme update twentytwelve --patch`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 themes.
      """

    When I run `wp theme get twentytwelve --field=version`
    Then STDOUT should be:
      """
      1.1.1
      """

  # Tests for --auto-update-indicated feature
  # Note: These tests verify the flag handling and error cases.
  # The actual update behavior when autoupdate is true from the server
  # cannot be easily tested as it requires mocking WordPress.org API responses.
  # The update functionality itself is handled by the existing update_many method.

  Scenario: Show auto_update_indicated field in theme list
    Given a WP install

    When I run `wp theme install twentytwelve --version=3.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme list --fields=name,version,update,auto_update_indicated`
    Then STDOUT should be a table containing rows:
      | name         | version | update    | auto_update_indicated |
      | twentytwelve | 3.0     | available | no                    |

  Scenario: Using --auto-update-indicated flag when no themes have auto-update indicated
    Given a WP install

    When I run `wp theme install twentytwelve --version=3.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme update --auto-update-indicated`
    Then STDOUT should be:
      """
      Success: No themes with server-indicated automatic updates available.
      """

  Scenario: Error when using --version with --auto-update-indicated
    Given a WP install

    When I try `wp theme update --auto-update-indicated --version=1.0.0`
    Then STDERR should be:
      """
      Error: Cannot use --version with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  Scenario: Error when using --minor with --auto-update-indicated
    Given a WP install

    When I try `wp theme update --auto-update-indicated --minor`
    Then STDERR should be:
      """
      Error: Cannot use --minor or --patch with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  Scenario: Error when using --patch with --auto-update-indicated
    Given a WP install

    When I try `wp theme update --auto-update-indicated --patch`
    Then STDERR should be:
      """
      Error: Cannot use --minor or --patch with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  Scenario: Error when specifying theme names with --auto-update-indicated
    Given a WP install

    When I try `wp theme update twentytwelve --auto-update-indicated`
    Then STDERR should be:
      """
      Error: Cannot specify theme names with --auto-update-indicated. This flag updates all themes with server-indicated automatic updates.
      """
    And the return code should be 1

  Scenario: Preview updates with --auto-update-indicated and --dry-run
    Given a WP install

    When I run `wp theme install twentytwelve --version=3.0 --force`
    Then STDOUT should not be empty

    When I run `wp theme update --auto-update-indicated --dry-run`
    Then STDOUT should be:
      """
      Success: No themes with server-indicated automatic updates available.
      """

  Scenario: Updating all themes should show the name of each theme as it is updated
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install storefront --version=1.0.0`
    Then STDOUT should not be empty

    When I run `wp theme install twentytwelve --version=1.0`
    Then STDOUT should not be empty

    When I try `wp theme update --all`
    Then STDOUT should contain:
      """
      Updating Storefront...
      """

    And STDOUT should contain:
      """
      Success: Updated 2 of 2 themes.
      """

  # The mu-plugin logs each batch of concurrent requests sent by the HTTP API.
  @require-wp-7.3
  Scenario: Updating several themes downloads their packages concurrently
    Given a WP install
    And an empty cache
    And an empty wp-content/themes directory
    And a wp-content/mu-plugins/log-batch-requests.php file:
      """
      <?php
      // Numbers each batch, so that the scenario can tell how many were sent.
      add_filter(
          'http_request_multiple_concurrency',
          static function ( $concurrency, $requests ) {
              static $batch = 0;
              ++$batch;
              WP_CLI::log( sprintf( 'Batch %d: %d requests.', $batch, count( $requests ) ) );
              return $concurrency;
          },
          10,
          2
      );
      // Shows that the logger was loaded, for the updates that send no batch.
      add_action(
          'upgrader_process_complete',
          static function () {
              WP_CLI::log( 'Batch logger loaded.' );
          }
      );
      """

    When I run `wp theme install storefront --version=1.0.0`
    And I run `wp theme install twentytwelve --version=1.0`
    And I try `wp theme update --all`
    Then STDOUT should contain:
      """
      Batch 1: 2 requests.
      """
    And STDOUT should not contain:
      """
      Batch 2:
      """
    And STDOUT should contain:
      """
      Success: Updated 2 of 2 themes.
      """

    # Packages in the cache are not downloaded again, so no batch is sent.
    When I run `wp theme install storefront --version=1.0.0 --force`
    And I run `wp theme install twentytwelve --version=1.0 --force`
    And I try `wp theme update --all`
    Then STDOUT should contain:
      """
      Batch logger loaded.
      """
    And STDOUT should not contain:
      """
      Batch 1:
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/theme/storefront-
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/theme/twentytwelve-
      """
    And STDOUT should contain:
      """
      Success: Updated 2 of 2 themes.
      """

  Scenario: Skip theme update when theme directory is a VCS checkout
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=3.0 --force
      """
    And I run `wp theme path twentytwelve --dir`
    And save STDOUT as {THEME_DIR}

    When I run `wp eval "is_dir( '{THEME_DIR}/.git' ) || mkdir( '{THEME_DIR}/.git', 0777, true ) || exit( 1 );"`
    And I try `wp theme update twentytwelve`
    Then STDERR should contain:
      """
      Warning: twentytwelve: Skipped update because a VCS checkout was detected. Use --include-vcs to override.
      """
    And STDERR should contain:
      """
      Error: No themes updated.
      """
    And the return code should be 1

  Scenario: Update theme in VCS checkout when --include-vcs is set
    Given a WP install
    And these installed themes:
      """
      twentytwelve --version=3.0 --force
      """
    And I run `wp theme path twentytwelve --dir`
    And save STDOUT as {THEME_DIR}

    When I run `wp eval "is_dir( '{THEME_DIR}/.git' ) || mkdir( '{THEME_DIR}/.git', 0777, true ) || exit( 1 );"`
    And I run `wp theme update twentytwelve --include-vcs`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 themes.
      """

  Scenario: Updating a theme whose own update mechanism is skipped with --skip-themes
    Given a WP install
    And a wp-content/themes/premium-theme-simulation/style.css file:
      """
      /*
      Theme Name: Premium Theme Simulation
      Description: Mimics a premium theme whose license does not allow downloading the update.
      Version: 1.0.0
      */
      """
    And a wp-content/themes/premium-theme-simulation/index.php file:
      """
      <?php
      """
    And a wp-content/themes/premium-theme-simulation/functions.php file:
      """
      <?php
      add_filter(
          'pre_set_site_transient_update_themes',
          function ( $transient ) {
              if ( ! is_object( $transient ) ) {
                  $transient = new stdClass();
              }

              $transient->response['premium-theme-simulation'] = [
                  'theme'       => 'premium-theme-simulation',
                  'new_version' => '2.0.0',
                  'url'         => '',
                  'package'     => '',
              ];

              return $transient;
          }
      );
      """
    And I run `wp theme activate premium-theme-simulation`

    # Update data fetched while themes are skipped must not be reused by later runs.
    When I run `wp theme list --skip-themes --fields=name,update`
    Then STDOUT should be a table containing rows:
      | name                     | update |
      | premium-theme-simulation | none   |

    When I try `wp theme update premium-theme-simulation`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDOUT should end with a table containing rows:
      | name                     | old_version | new_version | status |
      | premium-theme-simulation | 1.0.0       | 2.0.0       | Error  |
    And STDERR should contain:
      """
      Error: No themes updated (1 failed).
      """
    And the return code should be 1

    # Once the update data is refreshed without the theme's update mechanism, the theme must not be mistaken for being up to date.
    When I try `wp transient delete update_themes --network`
    And I try `wp theme update premium-theme-simulation --skip-themes`
    Then STDERR should be:
      """
      Warning: premium-theme-simulation: Could not determine whether an update is available. The theme's own update mechanism might not have run because --skip-themes is in effect.
      Error: No themes updated.
      """
    And STDOUT should be empty
    And the return code should be 1

    # Update data fetched while themes were skipped is not reused once themes are loaded again.
    When I try `wp theme update premium-theme-simulation`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDERR should contain:
      """
      Error: No themes updated (1 failed).
      """
    And the return code should be 1

  Scenario: Updating a theme whose update mechanism lives in a skipped companion plugin
    Given a WP install
    And a wp-content/themes/premium-theme-simulation/style.css file:
      """
      /*
      Theme Name: Premium Theme Simulation
      Description: Mimics a premium theme whose updates are provided by a companion plugin.
      Version: 1.0.0
      */
      """
    And a wp-content/themes/premium-theme-simulation/index.php file:
      """
      <?php
      """
    And a wp-content/plugins/premium-theme-updater/premium-theme-updater.php file:
      """
      <?php
      /**
       * Plugin Name: Premium Theme Updater
       * Description: Mimics a companion plugin providing updates for a premium theme.
       * Version: 1.0.0
       */

      add_filter(
          'pre_set_site_transient_update_themes',
          function ( $transient ) {
              if ( ! is_object( $transient ) ) {
                  $transient = new stdClass();
              }

              $transient->response['premium-theme-simulation'] = [
                  'theme'       => 'premium-theme-simulation',
                  'new_version' => '2.0.0',
                  'url'         => '',
                  'package'     => '',
              ];

              return $transient;
          }
      );
      """
    And I run `wp plugin activate premium-theme-updater`
    And I try `wp transient delete update_themes --network`

    When I try `wp theme update premium-theme-simulation`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDERR should contain:
      """
      Error: No themes updated (1 failed).
      """
    And the return code should be 1

    When I try `wp transient delete update_themes --network`
    And I try `wp theme update premium-theme-simulation --skip-plugins`
    Then STDERR should be:
      """
      Warning: premium-theme-simulation: Could not determine whether an update is available. The theme's own update mechanism might not have run because --skip-plugins is in effect.
      Error: No themes updated.
      """
    And the return code should be 1

    When I try `wp theme update premium-theme-simulation --skip-plugins --skip-themes`
    Then STDERR should be:
      """
      Warning: premium-theme-simulation: Could not determine whether an update is available. The theme's own update mechanism might not have run because --skip-plugins and --skip-themes are in effect.
      Error: No themes updated.
      """
    And the return code should be 1

    # Skipping only unrelated themes leaves the companion plugin running.
    When I try `wp theme update premium-theme-simulation --skip-themes=twentytwentyfive`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDERR should contain:
      """
      Error: No themes updated (1 failed).
      """
    And the return code should be 1
