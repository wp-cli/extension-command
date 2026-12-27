Feature: Update WordPress plugins

  @require-wp-5.2
  Scenario: Updating plugin with invalid version shouldn't remove the old version
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should not be empty

    When I run `wp plugin list --name=wordpress-importer --field=update_version`
    Then STDOUT should not be empty
    And save STDOUT as {UPDATE_VERSION}

    When I run `wp plugin list`
    Then STDOUT should be a table containing rows:
      | name               | status   | update    | version | update_version   | auto_update |
      | wordpress-importer | inactive | available | 0.5     | {UPDATE_VERSION} | off         |

    When I try `wp plugin update akismet --version=0.5.3`
    Then STDERR should be:
      """
      Error: Can't find the requested plugin's version 0.5.3 in the WordPress.org plugin repository (HTTP code 404).
      """
    And the return code should be 1

    When I run `wp plugin list`
    Then STDOUT should be a table containing rows:
      | name               | status   | update    | version | update_version   | auto_update |
      | wordpress-importer | inactive | available | 0.5     | {UPDATE_VERSION} | off         |

    When I run `wp plugin update wordpress-importer`
    Then STDOUT should not be empty

    When I run `wp plugin list`
    Then STDOUT should be a table containing rows:
      | name               | status   | update    | version           | update_version | auto_update |
      | wordpress-importer | inactive | none      | {UPDATE_VERSION}  |                | off         |

  @require-wp-5.5
  Scenario: Expose the files changed by a plugin update via a hook
    Given a WP install
    And a hook.php file:
      """
      <?php
      WP_CLI::add_hook(
          'plugin_update_finished',
          static function ( $files ) {
              WP_CLI::log( 'Hook fired with ' . ( count( $files ) > 0 ? 'files' : 'no files' ) );
              foreach ( $files as $file ) {
                  WP_CLI::log( 'Changed file: ' . $file );
              }
          }
      );
      """

    # WordPress normalizes file paths passed to wp_opcache_invalidate_file with forward slashes.
    When I run `wp eval "echo wp_normalize_path( WP_PLUGIN_DIR );"`
    Then save STDOUT as {NORMALIZED_PLUGIN_DIR}

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should not be empty

    When I run `wp plugin update wordpress-importer --require=hook.php`
    Then STDOUT should contain:
      """
      Hook fired with files
      """
    And STDOUT should contain:
      """
      Changed file: {NORMALIZED_PLUGIN_DIR}/wordpress-importer/wordpress-importer.php
      """
    And STDOUT should not contain:
      """
      Changed file: {NORMALIZED_PLUGIN_DIR}/wordpress-importer/readme.txt
      """

    When I run `wp plugin update wordpress-importer --require=hook.php`
    Then STDOUT should not contain:
      """
      Hook fired
      """

  Scenario: Error when both --minor and --patch are provided
    Given a WP install

    When I try `wp plugin update --patch --minor --all`
    Then STDERR should be:
      """
      Error: --minor and --patch cannot be used together.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Exclude plugin updates from bulk updates.
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should contain:
      """
      Downloading install
      """
    And STDOUT should contain:
      """
      package from https://downloads.wordpress.org/plugin/wordpress-importer.0.5.zip...
      """

    When I try `wp plugin status wordpress-importer`
    Then STDOUT should contain:
      """
      Update available
      """

    When I run `wp plugin update --all --exclude=wordpress-importer | grep 'Skipped'`
    Then STDOUT should contain:
      """
      wordpress-importer
      """

    When I try `wp plugin status wordpress-importer`
    Then STDOUT should contain:
      """
      Update available
      """

  @require-wp-5.2
  Scenario: Update a plugin to its latest patch release
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """

    When I run `wp plugin update wordpress-importer --patch`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 plugins.
      """

    When I run `wp plugin get wordpress-importer --field=version`
    Then STDOUT should be:
      """
      0.5.2
      """

  # Akismet currently requires WordPress 5.8
  @require-wp-5.8
  Scenario: Update a plugin to its latest minor release
    Given a WP install
    And these installed plugins:
      """
      akismet --version=2.5.4 --force
      """

    When I run `wp plugin update akismet --minor`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 plugins.
      """

    When I run `wp plugin get akismet --field=version`
    Then STDOUT should be:
      """
      2.6.1
      """

  @require-wp-5.2
  Scenario: Not giving a slug on update should throw an error unless --all given
    Given a WP install
    And an empty {PLUGIN_DIR} directory

    # No plugins installed. Don't give an error if --all given for BC.
    When I run `wp plugin update --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """

    When I run `wp plugin update --version=0.6 --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """

    # One plugin installed.
    Given these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """

    When I try `wp plugin update`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more plugins, or use --all.
      """
    And STDOUT should be empty

    When I run `wp plugin update --all`
    Then STDOUT should contain:
      """
      Success: Updated
      """

    When I run the previous command again
    Then STDOUT should be:
      """
      Success: Plugin already updated.
      """

    # Note: if given version then re-installs.
    When I run `wp plugin update --version=0.6 --all`
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 plugins.
      """

    When I run the previous command again
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 plugins.
      """

    # Two plugins installed.
    Given these installed plugins:
      """
      akismet --version=2.5.4
      """

    When I run `wp plugin update --all`
    Then STDOUT should contain:
      """
      Success: Updated
      """

    When I run the previous command again
    # BUG: note this message should be plural.
    Then STDOUT should be:
      """
      Success: Plugin already updated.
      """

    # Using version with all rarely makes sense and should probably error and do nothing.
    When I try `wp plugin update --version=2.5.4 --all`
    Then the return code should be 1
    And STDOUT should contain:
      """
      Success: Installed 1 of 1 plugins.
      """
    And STDERR should be:
      """
      Error: Can't find the requested plugin's version 2.5.4 in the WordPress.org plugin repository (HTTP code 404).
      """

  # Akismet currently requires WordPress 5.8
  # Skipped on Windows because chmod does not reliably enforce unwritable files cross-platform
  @require-wp-5.8 @skip-windows
  Scenario: Plugin updates that error should not report a success
    Given a WP install
    And these installed plugins:
      """
      akismet --version=4.0 --force
      """

    When I run `chmod -w wp-content/plugins/akismet`
    And I try `wp plugin update akismet`
    Then STDERR should contain:
      """
      Error:
      """
    And STDOUT should not contain:
      """
      Success:
      """

    When I run `chmod +w wp-content/plugins/akismet`
    And I try `wp plugin update akismet`
    Then STDERR should not contain:
      """
      Error:
      """
    And STDOUT should contain:
      """
      Success:
      """

  # Akismet currently requires WordPress 5.8, so there's a warning because of it.
  @require-wp-5.8
  Scenario: Excluding a missing plugin should not throw an error
    Given a WP install
    And I run `wp plugin update --all --exclude=missing-plugin`
    Then STDERR should be empty
    And STDOUT should contain:
      """
      Success:
      """
    And the return code should be 0

  # Skipped on Windows because of sed usage that would need to be refactored for compatibility.
  @require-wp-5.2 @skip-windows
  Scenario: Updating all plugins ignores an older no-update version
    Given a WP install
    And I run `wp plugin delete akismet`

    When I run `wp plugin install health-check --version=1.5.0`
    Then STDOUT should not be empty

    When I run `wp plugin install wordpress-importer --version=0.5`
    Then STDOUT should not be empty

    When I run `sed -i.bak 's/Version: .*/Version: 10000/' $(wp plugin path health-check)`
    Then STDOUT should be empty
    And the return code should be 0

    When I run `wp plugin update --all`
    Then STDERR should be empty
    And STDOUT should contain:
      """
      Success: Updated 1 of 1 plugins.
      """

  # Tests for --auto-update-indicated feature
  # Note: These tests verify the flag handling and error cases.
  # The actual update behavior when autoupdate is true from the server
  # cannot be easily tested as it requires mocking WordPress.org API responses.
  # The update functionality itself is handled by the existing update_many method.

  @require-wp-5.2
  Scenario: Show auto_update_indicated field in plugin list
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should not be empty

    When I run `wp plugin list --fields=name,version,update,auto_update_indicated`
    Then STDOUT should be a table containing rows:
      | name               | version | update    | auto_update_indicated |
      | wordpress-importer | 0.5     | available | no                    |

  @require-wp-5.2
  Scenario: Using --auto-update-indicated flag when no plugins have auto-update indicated
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should not be empty

    When I run `wp plugin update --auto-update-indicated`
    Then STDOUT should be:
      """
      Success: No plugins with server-indicated automatic updates available.
      """

  @require-wp-5.2
  Scenario: Error when using --version with --auto-update-indicated
    Given a WP install

    When I try `wp plugin update --auto-update-indicated --version=1.0.0`
    Then STDERR should be:
      """
      Error: Cannot use --version with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Error when using --minor with --auto-update-indicated
    Given a WP install

    When I try `wp plugin update --auto-update-indicated --minor`
    Then STDERR should be:
      """
      Error: Cannot use --minor or --patch with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Error when using --patch with --auto-update-indicated
    Given a WP install

    When I try `wp plugin update --auto-update-indicated --patch`
    Then STDERR should be:
      """
      Error: Cannot use --minor or --patch with --auto-update-indicated. The version is determined by the server.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Error when specifying plugin names with --auto-update-indicated
    Given a WP install

    When I try `wp plugin update akismet --auto-update-indicated`
    Then STDERR should be:
      """
      Error: Cannot specify plugin names with --auto-update-indicated. This flag updates all plugins with server-indicated automatic updates.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Preview updates with --auto-update-indicated and --dry-run
    Given a WP install

    When I run `wp plugin install wordpress-importer --version=0.5 --force`
    Then STDOUT should not be empty

    When I run `wp plugin update --auto-update-indicated --dry-run`
    Then STDOUT should be:
      """
      Success: No plugins with server-indicated automatic updates available.
      """

  @require-wp-5.2
  Scenario: Updating all plugins should show the name of each plugin as it is updated
    Given a WP install
    And I run `wp plugin delete akismet`

    When I run `wp plugin install health-check --version=1.5.0`
    Then STDOUT should not be empty

    When I run `wp plugin install wordpress-importer --version=0.5`
    Then STDOUT should not be empty

    When I try `wp plugin update --all`
    Then STDOUT should contain:
      """
      Updating Health Check & Troubleshooting...
      """

    And STDOUT should contain:
      """
      Success: Updated 2 of 2 plugins.
      """

  @require-wp-5.2
  Scenario: Updating several plugins caches each package
    Given a WP install
    And an empty cache
    And I run `wp plugin delete akismet`

    When I run `wp plugin install health-check --version=1.5.0`
    And I run `wp plugin install wordpress-importer --version=0.5`
    And I try `wp plugin update --all`
    Then STDOUT should not contain:
      """
      Using cached file
      """
    And STDOUT should contain:
      """
      Success: Updated 2 of 2 plugins.
      """

    When I run `wp plugin install health-check --version=1.5.0 --force`
    And I run `wp plugin install wordpress-importer --version=0.5 --force`
    And I try `wp plugin update --all`
    Then STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/plugin/health-check-
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/plugin/wordpress-importer-
      """
    And STDOUT should contain:
      """
      Success: Updated 2 of 2 plugins.
      """

  # The mu-plugin logs each batch of concurrent requests sent by the HTTP API.
  @require-wp-7.3
  Scenario: Updating several plugins downloads their packages concurrently
    Given a WP install
    And an empty cache
    And I run `wp plugin delete akismet`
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

    When I run `wp plugin install health-check --version=1.5.0`
    And I run `wp plugin install wordpress-importer --version=0.5`
    And I try `wp plugin update --all`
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
      Success: Updated 2 of 2 plugins.
      """

    # Packages in the cache are not downloaded again, so no batch is sent.
    When I run `wp plugin install health-check --version=1.5.0 --force`
    And I run `wp plugin install wordpress-importer --version=0.5 --force`
    And I try `wp plugin update --all`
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
      Using cached file '{SUITE_CACHE_DIR}/plugin/health-check-
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/plugin/wordpress-importer-
      """
    And STDOUT should contain:
      """
      Success: Updated 2 of 2 plugins.
      """

  @require-wp-7.3
  Scenario: Updating a single plugin downloads its package on its own
    Given a WP install
    And an empty cache
    And I run `wp plugin delete akismet`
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

    When I run `wp plugin install wordpress-importer --version=0.5`
    And I try `wp plugin update --all`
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
      Success: Updated 1 of 1 plugins.
      """

  @require-wp-5.2 @skip-windows
  Scenario: Failed plugin update keeps JSON output parseable
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """
    And I run `chmod -w wp-content/plugins/wordpress-importer`

    When I try `wp plugin update wordpress-importer --format=json`
    Then STDOUT should be JSON containing:
      """
      [{"name":"wordpress-importer","old_version":"0.5","status":"Error"}]
      """
    And STDERR should be empty
    And the return code should be 1

    When I run `chmod +w wp-content/plugins/wordpress-importer`

  @require-wp-5.2 @skip-windows
  Scenario: Failed plugin update keeps CSV output parseable
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """
    And I run `chmod -w wp-content/plugins/wordpress-importer`

    When I try `wp plugin update wordpress-importer --format=csv`
    Then STDOUT should be CSV containing:
      | name               | old_version | status |
      | wordpress-importer | 0.5         | Error  |
    And STDERR should be empty
    And the return code should be 1

    When I run `chmod +w wp-content/plugins/wordpress-importer`

  # Skipped on Windows because of mkdir usage that would need to be refactored for compatibility.
  @require-wp-5.2 @skip-windows
  Scenario: Skip plugin update when plugin directory is a VCS checkout
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """
    And I run `wp plugin path wordpress-importer --dir`
    And save STDOUT as {PLUGIN_DIR}

    When I run `mkdir {PLUGIN_DIR}/.git`
    And I try `wp plugin update wordpress-importer`
    Then STDERR should contain:
      """
      Warning: wordpress-importer: Skipped update because a VCS checkout was detected. Use --include-vcs to override.
      """
    And STDERR should contain:
      """
      Error: No plugins updated.
      """
    And the return code should be 1

  # Skipped on Windows because of mkdir usage that would need to be refactored for compatibility.
  @require-wp-5.2 @skip-windows
  Scenario: Update plugin in VCS checkout when --include-vcs is set
    Given a WP install
    And these installed plugins:
      """
      wordpress-importer --version=0.5 --force
      """
    And I run `wp plugin path wordpress-importer --dir`
    And save STDOUT as {PLUGIN_DIR}

    When I run `mkdir {PLUGIN_DIR}/.git`
    And I run `wp plugin update wordpress-importer --include-vcs`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 plugins.
      """

  Scenario: Updating a plugin whose own update mechanism is skipped with --skip-plugins
    Given a WP install
    And a wp-content/plugins/premium-updater-simulation/premium-updater-simulation.php file:
      """
      <?php
      /**
       * Plugin Name: Premium Updater Simulation
       * Description: Mimics a premium plugin whose license does not allow downloading the update.
       * Version: 1.0.0
       */

      add_filter(
          'pre_set_site_transient_update_plugins',
          function ( $transient ) {
              if ( ! is_object( $transient ) ) {
                  $transient = new stdClass();
              }

              $transient->response['premium-updater-simulation/premium-updater-simulation.php'] = (object) [
                  'id'          => 'premium-updater-simulation/premium-updater-simulation.php',
                  'slug'        => 'premium-updater-simulation',
                  'plugin'      => 'premium-updater-simulation/premium-updater-simulation.php',
                  'new_version' => '2.0.0',
                  'url'         => '',
                  'package'     => '',
              ];

              return $transient;
          }
      );
      """
    And I run `wp plugin activate premium-updater-simulation`

    # Update data fetched while plugins are skipped must not be reused by later runs.
    When I run `wp plugin list --skip-plugins --fields=name,update`
    Then STDOUT should be a table containing rows:
      | name                       | update |
      | premium-updater-simulation | none   |

    When I try `wp plugin update premium-updater-simulation`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDOUT should end with a table containing rows:
      | name                       | old_version | new_version | status |
      | premium-updater-simulation | 1.0.0       | 2.0.0       | Error  |
    And STDERR should contain:
      """
      Error: No plugins updated (1 failed).
      """
    And the return code should be 1

    # Once the update data is refreshed without the plugin's update mechanism, the plugin must not be mistaken for being up to date.
    When I try `wp transient delete update_plugins --network`
    And I try `wp plugin update premium-updater-simulation --skip-plugins`
    Then STDERR should be:
      """
      Warning: premium-updater-simulation: Could not determine whether an update is available. The plugin's own update mechanism might not have run because --skip-plugins is in effect.
      Error: No plugins updated.
      """
    And STDOUT should be empty
    And the return code should be 1

    # Plugins that WordPress.org reported on are not affected.
    When I try `wp plugin update --all --skip-plugins --dry-run`
    Then STDERR should contain:
      """
      Warning: premium-updater-simulation: Could not determine whether an update is available. The plugin's own update mechanism might not have run because --skip-plugins is in effect.
      """

    # Excluded plugins are not warned about.
    When I try `wp plugin update --all --skip-plugins --exclude=premium-updater-simulation --dry-run`
    Then STDERR should not contain:
    """
    premium-updater-simulation
    """

    # Update data fetched while plugins were skipped is not reused once plugins are loaded again.
    When I try `wp plugin update premium-updater-simulation`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDERR should contain:
      """
      Error: No plugins updated (1 failed).
      """
    And the return code should be 1

    # Skipping other plugins leaves the plugin's update mechanism running.
    When I try `wp transient delete update_plugins --network`
    And I try `wp plugin update premium-updater-simulation --skip-plugins=akismet`
    Then STDERR should contain:
      """
      Warning: Update package not available.
      """
    And STDERR should contain:
      """
      Error: No plugins updated (1 failed).
      """
    And the return code should be 1
