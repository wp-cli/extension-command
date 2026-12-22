Feature: Manage WordPress themes

  Scenario: Theme status command is deprecated
    Given a WP install

    When I try `wp theme status`
    Then STDERR should contain:
      """
      Warning: The `theme status` command is deprecated. Use `wp theme list` or `wp theme get <theme>` instead.
      """
    And the return code should be 0

  Scenario: Installing and deleting theme
    Given a WP install
    And only these installed and active themes:
      """
      twentyeleven
      """

    When I run `wp theme install twentytwelve`
    Then STDOUT should not be empty

    When I try `wp theme status twentytwelve`
    Then STDOUT should contain:
      """
      Theme twentytwelve details:
          Name: Twenty Twelve
      """

    When I run `wp theme path twentytwelve`
    Then STDOUT should contain:
      """
      /themes/twentytwelve/style.css
      """

    When I run `wp option get stylesheet`
    Then save STDOUT as {PREVIOUS_THEME}

    When I run `wp theme activate twentytwelve`
    Then STDOUT should be:
      """
      Success: Switched to 'Twenty Twelve' theme.
      """

    When I try `wp theme delete twentytwelve`
    Then STDERR should be:
      """
      Warning: Can't delete the currently active theme: twentytwelve
      Error: No themes deleted.
      """
    And STDOUT should be empty
    And the return code should be 1

    When I run `wp theme activate {PREVIOUS_THEME}`
    Then STDOUT should not be empty

    When I run `wp theme delete twentytwelve`
    Then STDOUT should not be empty

    When I try the previous command again
    Then STDERR should be:
      """
      Warning: The 'twentytwelve' theme could not be found.
      """
    And STDOUT should be:
      """
      Success: Theme already deleted.
      """
    And the return code should be 0

    When I run `wp theme list`
    Then STDOUT should not be empty

  Scenario: Checking theme status without theme parameter
    Given a WP install

    And these installed and active themes:
      """
      classic
      """
    When I run `wp theme list --field=name --status=inactive | xargs wp theme delete`
    And I try `wp theme status`
    Then STDOUT should be:
      """
      1 installed theme:
        A classic 1.6

      Legend: A = Active
      """

  Scenario: Install a theme, activate, then force install an older version of the theme
    Given a WP install
    And only these installed and active themes:
      """
      twentyeleven
      """

    When I run `wp theme install twentytwelve --version=1.4`
    Then STDOUT should not be empty

    When I run `wp theme list --name=twentytwelve --field=update_version`
    Then STDOUT should not be empty
    And save STDOUT as {UPDATE_VERSION}

    When I run `wp theme list`
    Then STDOUT should be a table containing rows:
      | name            | status   | update    | version | update_version   | auto_update | type    |
      | twentytwelve    | inactive | available | 1.4     | {UPDATE_VERSION} | off         | classic |

    When I run `wp theme activate twentytwelve`
    Then STDOUT should not be empty

    # Ensure no other themes interfere with update.
    When I run `wp theme list --status=inactive --field=name | xargs wp theme delete`
    Then STDOUT should contain:
      """
      Success: Deleted
      """

    When I run `wp theme install twentytwelve --version=1.5 --force`
    Then STDOUT should not be empty

    When I run `wp theme list`
    Then STDOUT should be a table containing rows:
      | name            | status   | update    | version | update_version   | auto_update | type    |
      | twentytwelve    | active   | available | 1.5     | {UPDATE_VERSION} | off         | classic |

    When I try `wp theme update`
    Then STDERR should be:
      """
      Error: Please specify one or more themes, or use --all.
      """
    And the return code should be 1

    When I run `wp theme update --all --format=summary | grep 'updated successfully from'`
    Then STDOUT should contain:
      """
      Twenty Twelve updated successfully from version 1.5 to version
      """

    When I run `wp theme install twentytwelve --version=1.4 --force`
    Then STDOUT should not be empty

    When I run `wp theme update --all`
    Then STDOUT should contain:
      """
      Success: Updated 1 of 1 themes.
      """

  Scenario: Exclude theme from bulk updates.
    Given a WP install
    And only these installed and active themes:
      """
      twentyeleven
      """

    When I run `wp theme install twentytwelve --version=1.4 --force`
    Then STDOUT should contain:
      """
      Downloading install
      """
    And STDOUT should contain:
      """
      package from https://downloads.wordpress.org/theme/twentytwelve.1.4.zip...
      """

    When I run `wp theme activate twentytwelve`
    Then STDOUT should not be empty

    # Ensure no other themes interfere with update.
    When I run `wp theme list --status=inactive --field=name | xargs wp theme delete`
    Then STDOUT should contain:
      """
      Success: Deleted
      """

    When I try `wp theme status twentytwelve`
    Then STDOUT should contain:
      """
      Update available
      """

    When I run `wp theme update --all --exclude=twentytwelve | grep 'Skipped'`
    Then STDOUT should contain:
      """
      twentytwelve
      """

    When I try `wp theme status twentytwelve`
    Then STDOUT should contain:
      """
      Update available
      """

  Scenario: Get the path of an installed theme
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install twentytwelve`
    Then STDOUT should not be empty

    When I run `wp theme path twentytwelve --dir`
    Then STDOUT should contain:
      """
      wp-content/themes/twentytwelve
      """

  Scenario: Activate an already active theme
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install twentytwelve`
    Then STDOUT should not be empty

    When I run `wp theme activate twentytwelve`
    Then STDOUT should be:
      """
      Success: Switched to 'Twenty Twelve' theme.
      """

    When I try `wp theme activate twentytwelve`
    Then STDERR should be:
      """
      Warning: The 'Twenty Twelve' theme is already active.
      """
    And STDOUT should be empty
    And the return code should be 0

  @require-wp-5.3
  Scenario: Flag `--skip-update-check` skips update check when running `wp theme list`
    Given a WP install

    When I run `wp theme install astra --version=1.0.0`
    Then STDOUT should contain:
      """
      Theme installed successfully.
      """

    When I run `wp theme list --fields=name,status,update`
    Then STDOUT should be a table containing rows:
      | name      | status   | update    |
      | astra     | inactive | available |

    When I run `wp transient delete update_themes --network`
    Then STDOUT should be:
      """
      Success: Transient deleted.
      """

    When I run `wp theme list --fields=name,status,update --skip-update-check --debug=http`
    Then STDERR should not contain:
      """
      HTTP POST request to https://api.wordpress.org/themes/update-check
      """
    And STDOUT should be a table containing rows:
      | name      | status   | update |
      | astra     | inactive | none   |

  Scenario: Doing wp theme list does a force check by default, deleting any existing transient values
    Given a WP install

    When I run `wp theme list`
    Then STDOUT should not be empty

    When I run `wp eval "set_site_transient( 'update_themes', (object) array_merge( (array) get_site_transient( 'update_themes' ), array( 'last_checked' => time() + DAY_IN_SECONDS ) ) );"`
    And I run `wp eval "echo get_site_transient( 'update_themes' )->last_checked;"`
    Then STDOUT should be a number
    And save STDOUT as {LAST_UPDATED}

    When I run `wp theme list --skip-update-check`
    Then STDOUT should not be empty

    When I run `wp eval "echo get_site_transient( 'update_themes' )->last_checked;"`
    Then STDOUT should be:
      """
      {LAST_UPDATED}
      """

    When I run `wp theme list`
    Then STDOUT should not be empty

    When I run `wp eval "echo get_site_transient( 'update_themes' )->last_checked;"`
    Then STDOUT should not contain:
      """
      {LAST_UPDATED}
      """

  Scenario: Install a theme when the theme directory doesn't yet exist
    Given a WP install
    And an empty wp-content/themes directory

    When I run `rm -rf wp-content/themes`
    And I run `wp eval "if ( is_dir('wp-content/themes') ) echo 'fail';"`
    Then STDOUT should be empty

    When I run `wp theme install twentytwelve --activate`
    Then STDOUT should not be empty

    When I run `wp theme list --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name            | status   |
      | twentytwelve    | active   |

  Scenario: Attempt to activate or fetch a broken theme
    Given a WP install

    When I run `wp eval "is_dir( 'wp-content/themes/myth' ) || mkdir( 'wp-content/themes/myth', 0777, true ) || exit( 1 );"`
    Then the wp-content/themes/myth directory should exist

    When I try `wp theme activate myth`
    Then STDERR should contain:
      """
      Error: Stylesheet is missing.
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme get myth`
    Then STDERR should contain:
      """
      Error: Stylesheet is missing.
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme status myth`
    Then STDERR should be:
      """
      Warning: The `theme status` command is deprecated. Use `wp theme list` or `wp theme get <theme>` instead.
      Error: Stylesheet is missing.
      """
    And STDOUT should be empty
    And the return code should be 1

    When I run `wp theme install myth --force`
    Then STDOUT should contain:
      """
      Theme updated successfully.
      """

  @require-wp-5.7
  Scenario: Enabling and disabling a theme
    Given a WP multisite install
    And these installed themes:
      """
      oceanly
      oceanly-green
      """

    When I try `wp option get allowedthemes`
    Then the return code should be 1
    # STDERR may or may not be empty, depending on WP-CLI version.
    And STDOUT should be empty

    When I run `wp theme enable oceanly-green`
    Then STDOUT should contain:
      """
      Success: Enabled the 'Oceanly Green' theme.
      """

    When I run `wp option get allowedthemes`
    Then STDOUT should contain:
      """
      'oceanly-green' => true
      """

    When I run `wp theme disable oceanly-green`
    Then STDOUT should contain:
      """
      Success: Disabled the 'Oceanly Green' theme.
      """

    When I run `wp option get allowedthemes`
    Then STDOUT should not contain:
      """
      'oceanly-green' => true
      """

    When I run `wp theme enable oceanly-green --activate`
    Then STDOUT should contain:
      """
      Success: Enabled the 'Oceanly Green' theme.
      Success: Switched to 'Oceanly Green' theme.
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp network meta get 1 allowedthemes`
    Then STDOUT should not contain:
      """
      'oceanly-green' => true
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp theme enable oceanly-green --network`
    Then STDOUT should contain:
      """
      Success: Network enabled the 'Oceanly Green' theme.
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp network meta get 1 allowedthemes`
    Then STDOUT should contain:
      """
      'oceanly-green' => true
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp theme disable oceanly-green --network`
    Then STDOUT should contain:
      """
      Success: Network disabled the 'Oceanly Green' theme.
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp network meta get 1 allowedthemes`
    Then STDOUT should not contain:
      """
      'oceanly-green' => true
      """

  Scenario: Enabling and disabling a theme without multisite
    Given a WP install

    When I try `wp theme enable twentytwelve`
    Then STDERR should contain:
      """
      Error: This is not a multisite install
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme disable twentytwelve`
    Then STDERR should contain:
      """
      Error: This is not a multisite install
      """
    And STDOUT should be empty
    And the return code should be 1

  @require-wp-5.7
  Scenario: Install and attempt to activate a child theme without its parent
    Given a WP install
    And these installed themes:
      """
      oceanly-green
      """
    And I run `rm -rf wp-content/themes/oceanly`

    When I try `wp theme activate oceanly-green`
    Then STDERR should contain:
      """
      Error: The parent theme is missing. Please install the "oceanly" parent theme.
      """
    And STDOUT should be empty
    And the return code should be 1

  @require-wp-5.7
  Scenario: List an active theme with its parent
    Given a WP install
    And these installed themes:
      """
      oceanly
      """
    And these installed and active themes:
      """
      oceanly-green
      """

    # Hybrid_Registry throws warning for PHP 8+.
    When I try `wp theme list --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | oceanly-green | active   |
      | oceanly       | parent   |

  @require-wp-5.7
  Scenario: List broken themes (child theme without parent)
    Given a WP install
    And these installed themes:
      """
      oceanly
      oceanly-green
      """
    
    When I run `wp theme list --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | oceanly-green | inactive |
      | oceanly       | inactive |
    
    When I run `wp theme delete oceanly`
    Then STDOUT should contain:
      """
      Deleted 'oceanly' theme.
      """
    
    When I run `wp theme list --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | oceanly-green | inactive |
    
    When I try `wp theme activate oceanly-green`
    Then STDERR should contain:
      """
      Error: The parent theme is missing. Please install the "oceanly" parent theme.
      """
    
    When I try `wp theme install oceanly-green`
    Then STDERR should contain:
      """
      Warning: oceanly-green: Theme already installed.
      """

  Scenario: When updating a theme --format should be the same when using --dry-run
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install --force twentytwelve --version=1.0`
    Then STDOUT should not be empty

    When I run `wp theme list --name=twentytwelve --field=update_version`
    Then save STDOUT as {UPDATE_VERSION}

    When I run `wp theme update twentytwelve --format=summary --dry-run`
    Then STDOUT should contain:
      """
      Available theme updates:
      Twenty Twelve update from version 1.0 to version {UPDATE_VERSION}
      """

    When I run `wp theme update twentytwelve --format=json --dry-run`
    Then STDOUT should be JSON containing:
      """
      [{"name":"twentytwelve","status":"inactive","version":"1.0","update_version":"{UPDATE_VERSION}"}]
      """

    When I run `wp theme update twentytwelve --format=csv --dry-run`
    Then STDOUT should contain:
      """
      name,status,version,update_version
      twentytwelve,inactive,1.0,{UPDATE_VERSION}
      """

  Scenario: When updating a theme --dry-run cannot be used when specifying a specific version.
    Given a WP install

    When I try `wp theme update --all --version=whatever --dry-run`
    Then STDERR should be:
      """
      Error: --dry-run cannot be used together with --version.
      """
    And the return code should be 1

  Scenario: Check json and csv formats when updating a theme
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install --force twentytwelve --version=1.0`
    Then STDOUT should not be empty

    When I run `wp theme list --name=twentytwelve --field=update_version`
    Then save STDOUT as {UPDATE_VERSION}

    When I run `wp theme update twentytwelve --format=json`
    Then STDOUT should contain:
      """
      [{"name":"twentytwelve","old_version":"1.0","new_version":"{UPDATE_VERSION}","status":"Updated"}]
      """

    When I run `wp theme install --force twentytwelve --version=1.0`
    Then STDOUT should not be empty

    When I run `wp theme update twentytwelve --format=csv`
    Then STDOUT should contain:
      """
      name,old_version,new_version,status
      twentytwelve,1.0,{UPDATE_VERSION},Updated
      """

  @require-wp-5.7
  Scenario: Automatically install parent theme for a child theme
    Given a WP install

    When I try `wp theme status oceanly`
    Then STDERR should contain:
      """
      Error: The 'oceanly' theme could not be found.
      """
    And STDOUT should be empty
    And the return code should be 1

    When I run `wp theme install oceanly-green`
    Then STDOUT should contain:
      """
      This theme requires a parent theme. Checking if it is installed
      """

    When I try `wp theme status oceanly`
    Then STDOUT should contain:
      """
      Theme oceanly details:
      """
    And STDERR should contain:
      """
      Warning: The `theme status` command is deprecated. Use `wp theme list` or `wp theme get <theme>` instead.
      """

  Scenario: Get status field in theme detail
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install twentytwelve`
    Then STDOUT should not be empty

    When I run `wp theme get twentytwelve`
    Then STDOUT should be a table containing rows:
    | Field   | Value     |
    | status  | inactive  |

    When I run `wp theme get twentytwelve --field=status`
    Then STDOUT should be:
      """
      inactive
      """

    When I run `wp theme activate twentytwelve`
    Then STDOUT should not be empty

    When I run `wp theme get twentytwelve --field=status`
    Then STDOUT should be:
      """
      active
      """

  Scenario: Theme activation fails when slug does not match exactly
    Given a WP install
    And an empty wp-content/themes directory

    When I run `wp theme install twentytwelve`
    Then the return code should be 0

    When I try `wp theme activate TwentyTwelve`
    Then STDERR should contain:
      """
      Error: The 'TwentyTwelve' theme could not be found. Did you mean 'twentytwelve'?
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme activate twentytwelve3`
    Then STDERR should contain:
      """
      Error: The 'twentytwelve3' theme could not be found. Did you mean 'twentytwelve'?
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme activate twentytwelves2`
    Then STDERR should contain:
      """
      Error: The 'twentytwelves2' theme could not be found. Did you mean 'twentytwelve'?
      """
    And STDOUT should be empty
    And the return code should be 1

    When I try `wp theme activate completelyoff`
    Then STDERR should contain:
      """
      Error: The 'completelyoff' theme could not be found.
      """
    And STDERR should not contain:
      """
      Did you mean
      """
    And STDOUT should be empty
    And the return code should be 1

  Scenario: Only valid status filters are accepted when listing themes
    Given a WP install

    When I run `wp theme list`
    Then STDERR should be empty

    When I run `wp theme list --status=active`
    Then STDERR should be empty

    When I try `wp theme list --status=invalid-status`
    Then STDERR should be:
      """
      Error: Parameter errors:
       Invalid value specified for 'status' (Filter the output by theme status.)
      """
  @require-wp-5.7
  Scenario: Parent theme is active when its child is active
    Given a WP install
    And only these installed themes:
      """
      twentytwelve
      """
    And these installed and active themes:
      """
      oceanly-green
      """

    When I run `wp theme is-active oceanly-green`
    Then the return code should be 0

    When I run `wp theme is-active oceanly`
    Then the return code should be 0

    When I try `wp theme is-active twentytwelve`
    Then the return code should be 1

  Scenario: Excluding a missing theme should not throw an error
    Given a WP install
    And only these installed and active themes:
      """
      twentytwelve --version=1.5
      """
    And I run `wp theme update --all --exclude=missing-theme`
    Then STDERR should be empty
    And STDOUT should contain:
      """
      Success:
      """
    And the return code should be 0

  @require-wp-5.5
  Scenario: Listing themes should include auto_update
    Given a WP install
    When I run `wp theme list --fields=auto_update`
    Then STDOUT should be a table containing rows:
      | auto_update          |
      | off                  |

    When I run `wp theme auto-updates enable --all`
    And I try `wp theme list --fields=auto_update`
    Then STDOUT should be a table containing rows:
      | auto_update          |
      | on                   |

  Scenario: Show theme update as unavailable if it doesn't meet WordPress requirements
    Given a WP install
    And a wp-content/themes/example/style.css file:
      """
      /*
      Theme Name: example
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And that HTTP requests to https://api.wordpress.org/themes/update-check/1.1/ will respond with:
      """
      HTTP/1.1 200 OK

      {
        "themes": {
          "example": {
            "theme": "example",
            "new_version": "2.0.0",
            "requires": "100",
            "requires_php": "5.6"
          }
        },
        "translations": [],
        "no_update": []
      }
      """

    When I run `wp theme list`
    Then STDOUT should be a table containing rows:
      | name            | status   | update       | version  | update_version   | auto_update | type    | requires | requires_php   |
      | example         | inactive | unavailable  | 1.0.0    | 2.0.0            | off         | classic | 100      | 5.6            |

    When I try `wp theme update example`
    Then STDERR should contain:
      """
      Warning: example: This update requires WordPress version 100
      """

  Scenario: Show theme update as available on a pre-release of the required WordPress version
    Given a WP install
    And a wp-content/themes/example/style.css file:
      """
      /*
      Theme Name: example
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/themes/example-newer/style.css file:
      """
      /*
      Theme Name: example-newer
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example-newer/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/mu-plugins/mock-wp-version.php file:
      """
      <?php
      add_action(
          'wp_loaded',
          static function () {
              $GLOBALS['wp_version'] = '6.8-beta1';
          }
      );
      """
    And that HTTP requests to https://api.wordpress.org/themes/update-check/1.1/ will respond with:
      """
      HTTP/1.1 200 OK

      {
        "themes": {
          "example": {
            "theme": "example",
            "new_version": "2.0.0",
            "requires": "6.8",
            "requires_php": "5.6"
          },
          "example-newer": {
            "theme": "example-newer",
            "new_version": "2.0.0",
            "requires": "6.9",
            "requires_php": "5.6"
          }
        },
        "translations": [],
        "no_update": []
      }
      """

    When I run `wp theme list --fields=name,update,update_version,requires`
    Then STDOUT should be a table containing rows:
      | name          | update      | update_version | requires |
      | example       | available   | 2.0.0          | 6.8      |
      | example-newer | unavailable | 2.0.0          | 6.9      |

    When I try `wp theme update example-newer`
    Then STDERR should contain:
      """
      Warning: example-newer: This update requires WordPress version 6.9, but the version installed is 6.8-beta1.
      """

  Scenario: Compare three-part WordPress version requirements for theme updates
    Given a WP install
    And a wp-content/themes/example-zero/style.css file:
      """
      /*
      Theme Name: example-zero
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example-zero/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/themes/example-patch/style.css file:
      """
      /*
      Theme Name: example-patch
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example-patch/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/themes/example-newer/style.css file:
      """
      /*
      Theme Name: example-newer
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example-newer/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a mock-wp-version.txt file:
      """
      6.8.2
      """
    And a wp-content/mu-plugins/mock-wp-version.php file:
      """
      <?php
      add_action(
          'wp_loaded',
          static function () {
              $version = file_get_contents( ABSPATH . 'mock-wp-version.txt' );
              if ( false !== $version ) {
                  $GLOBALS['wp_version'] = trim( $version );
              }
          }
      );
      """
    And that HTTP requests to https://api.wordpress.org/themes/update-check/1.1/ will respond with:
      """
      HTTP/1.1 200 OK

      {
        "themes": {
          "example-zero": {
            "theme": "example-zero",
            "new_version": "2.0.0",
            "requires": "6.8.0",
            "requires_php": "5.6"
          },
          "example-patch": {
            "theme": "example-patch",
            "new_version": "2.0.0",
            "requires": "6.8.1",
            "requires_php": "5.6"
          },
          "example-newer": {
            "theme": "example-newer",
            "new_version": "2.0.0",
            "requires": "6.8.3",
            "requires_php": "5.6"
          }
        },
        "translations": [],
        "no_update": []
      }
      """

    When I run `wp theme list --fields=name,update,update_version,requires`
    Then STDOUT should be a table containing rows:
      | name          | update      | update_version | requires |
      | example-zero  | available   | 2.0.0          | 6.8.0    |
      | example-patch | available   | 2.0.0          | 6.8.1    |
      | example-newer | unavailable | 2.0.0          | 6.8.3    |

    When I try `wp theme update example-newer`
    Then STDERR should contain:
      """
      Warning: example-newer: This update requires WordPress version 6.8.3, but the version installed is 6.8.2.
      """

    Given a mock-wp-version.txt file:
      """
      6.8-beta1
      """

    When I run `wp theme list --fields=name,update,update_version,requires`
    Then STDOUT should be a table containing rows:
      | name          | update      | update_version | requires |
      | example-zero  | available   | 2.0.0          | 6.8.0    |
      | example-patch | unavailable | 2.0.0          | 6.8.1    |
      | example-newer | unavailable | 2.0.0          | 6.8.3    |

    When I try `wp theme update example-patch`
    Then STDERR should contain:
      """
      Warning: example-patch: This update requires WordPress version 6.8.1, but the version installed is 6.8-beta1.
      """

  Scenario: Show theme update as unavailable if it doesn't meet PHP requirements
    Given a WP install
    And a wp-content/themes/example/style.css file:
      """
      /*
      Theme Name: example
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And that HTTP requests to https://api.wordpress.org/themes/update-check/1.1/ will respond with:
      """
      HTTP/1.1 200 OK

      {
        "themes": {
          "example": {
            "theme": "example",
            "new_version": "2.0.0",
            "requires": "3.7",
            "requires_php": "100"
          }
      },
        "translations": [],
        "no_update": []
      }
      """

    When I run `wp theme list`
    Then STDOUT should be a table containing rows:
      | name            | status   | update       | version  | update_version   | auto_update | type    | requires | requires_php   |
      | example         | inactive | unavailable  | 1.0.0    | 2.0.0            | off         | classic | 3.7     | 100            |

    When I try `wp theme update example`
    Then STDERR should contain:
      """
      Warning: example: This update requires PHP version 100
      """

  Scenario: The unavailable reason of one theme does not leak into other themes
    Given a WP install
    And a wp-content/themes/aaa-example/style.css file:
      """
      /*
      Theme Name: aaa-example
      Version: 1.0.0
      */
      """
    And a wp-content/themes/aaa-example/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/themes/zzz-example/style.css file:
      """
      /*
      Theme Name: zzz-example
      Version: 1.0.0
      */
      """
    And a wp-content/themes/zzz-example/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And that HTTP requests to https://api.wordpress.org/themes/update-check/1.1/ will respond with:
      """
      HTTP/1.1 200 OK

      {
        "themes": {
          "aaa-example": {
            "theme": "aaa-example",
            "new_version": "2.0.0",
            "requires": "3.7",
            "requires_php": "100"
          }
      },
        "translations": [],
        "no_update": []
      }
      """

    When I run `wp theme list --fields=name,update,update_unavailable_reason --format=csv`
    Then STDOUT should contain:
      """
      aaa-example,unavailable,"This update requires PHP version 100
      """
    And STDOUT should contain:
      """
      zzz-example,none,
      """
    And STDOUT should not contain:
      """
      zzz-example,none,"
      """

  @require-wp-5.9
  Scenario: Check theme type field for block themes
    Given a WP install

    When I run `wp theme list --fields=name,type`
    Then STDOUT should be a table containing rows:
      | name              | type    |
      | twentytwentyfour  | block   |

    When I run `wp theme get twentytwentyfour --field=type`
    Then STDOUT should be:
      """
      block
      """

  Scenario: Check theme type field for classic themes
    Given a WP install

    And these installed themes:
      """
      twentytwelve --force
      """
    When I run `wp theme list --fields=name,type --name=twentytwelve`
    Then STDOUT should be a table containing rows:
      | name         | type    |
      | twentytwelve | classic |

    When I run `wp theme get twentytwelve --field=type`
    Then STDOUT should be:
      """
      classic
      """

  Scenario: Filter theme list by multiple names
    Given a WP install
    And only these installed themes:
      """
      twentytwelve
      """
    And these installed and active themes:
      """
      twentyeleven
      """

    When I run `wp theme list --name=twentytwelve,twentyeleven --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | twentyeleven  | active   |
      | twentytwelve  | inactive |

    When I run `wp theme list --name=twentytwelve --name=twentyeleven --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | twentyeleven  | active   |
      | twentytwelve  | inactive |

    When I run `wp theme list --status=active,inactive --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | twentyeleven  | active   |
      | twentytwelve  | inactive |

    When I run `wp theme list --status=active --status=inactive --fields=name,status`
    Then STDOUT should be a table containing rows:
      | name          | status   |
      | twentyeleven  | active   |
      | twentytwelve  | inactive |

  # The update check only lists themes without an update in `no_update` since WordPress 5.5.
  @require-wp-5.5
  Scenario: Flag themes whose version is higher than the one on WordPress.org without a request per theme
    Given a WP install
    And these installed themes:
      """
      twentytwelve --force
      """
    And I run `sed -i.bak 's/^Version: .*/Version: 99.0/' wp-content/themes/twentytwelve/style.css`
    And a wp-content/themes/my-local-theme/style.css file:
      """
      /*
      Theme Name: My Local Theme
      Version: 1.0
      */
      """
    And a wp-content/themes/my-local-theme/index.php file:
      """
      <?php
      """
    # The latest versions come from the update check, not from a theme information request per theme.
    And that HTTP requests to api.wordpress.org/themes/info/ will respond with:
      """
      HTTP/1.1 500 Internal Server Error
      Content-Type: text/plain

      Error
      """

    When I run `wp theme list --fields=name,update,version`
    Then STDOUT should be a table containing rows:
      | name           | update                       | version |
      | twentytwelve   | version higher than expected | 99.0    |
      | my-local-theme | none                         | 1.0     |

    When I try `wp theme update twentytwelve`
    Then STDERR should contain:
      """
      Warning: twentytwelve: version higher than expected.
      """
