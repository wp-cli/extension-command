Feature: Install WordPress themes

  Background:
    Given a WP install
    And an empty wp-content/themes directory

  Scenario: Return code is 1 when one or more theme installations fail
    When I try `wp theme install twentytwelve twentytwelve-not-a-theme`
    Then STDERR should contain:
      """
      Warning:
      """
    And STDERR should contain:
      """
      twentytwelve-not-a-theme
      """
    And STDERR should contain:
      """
      Error: Only installed 1 of 2 themes.
      """
    And STDOUT should contain:
      """
      Installing Twenty Twelve
      """
    And STDOUT should contain:
      """
      Theme installed successfully.
      """
    And the return code should be 1

    When I try `wp theme install twentytwelve`
    Then STDOUT should be:
      """
      Success: Theme already installed.
      """
    And STDERR should be:
      """
      Warning: twentytwelve: Theme already installed.
      """
    And the return code should be 0

    When I try `wp theme install twentytwelve-not-a-theme`
    Then STDERR should contain:
      """
      Warning:
      """
    And STDERR should contain:
      """
      twentytwelve-not-a-theme
      """
    And STDERR should contain:
      """
      Error: No themes installed.
      """
    And STDOUT should be empty
    And the return code should be 1

  Scenario: Ensure automatic parent theme installation uses http cacher
    Given a WP install
    And an empty cache

    When I run `wp theme install oceanly`
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 themes.
      """
    And STDOUT should not contain:
      """
      Using cached file
      """

    When I run `wp theme uninstall oceanly`
    Then STDOUT should contain:
      """
      Success: Deleted 1 of 1 themes.
      """

    When I run `wp theme install oceanly-green`
    Then STDOUT should contain:
      """
      Success: Installed 1 of 1 themes.
      """
    And STDOUT should contain:
      """
      This theme requires a parent theme.
      """
    And STDOUT should contain:
      """
      Using cached file
      """

  Scenario: Verify installed theme activation
    When I run `wp theme install twentytwelve`
    Then STDOUT should not be empty

    When I try `wp theme install twentytwelve --activate`
    Then STDERR should contain:
      """
      Warning: twentytwelve: Theme already installed.
      """

    And STDOUT should contain:
      """
      Activating 'twentytwelve'...
      Success: Switched to 'Twenty Twelve' theme.
      Success: Theme already installed.
      """

  Scenario: Installation of multiple themes with activate
    When I try `wp theme install twentytwelve twentyeleven --activate`
    Then STDERR should contain:
      """
      Warning: Only this single theme will be activated: twentyeleven
      """

    When I run `wp theme list --field=name`
    Then STDOUT should contain:
      """
      twentyeleven
      twentytwelve
      """

    When I run `wp theme list --field=name --status=active`
    Then STDOUT should contain:
      """
      twentyeleven
      """

  Scenario: Can't install theme that requires a newer version of WordPress
    Given a WP install

    # May produce a warning if the checksums for the version being replaced cannot be retrieved, e.g. for a development build.
    When I try `wp core download --version=6.4 --force`
    Then the return code should be 0

    When I run `rm -r wp-content/themes/*`
    And I try `wp theme install twentytwentyfive`
    Then STDERR should contain:
      """
      Warning: twentytwentyfive: This theme does not work with your version of WordPress.
      """

    And STDERR should contain:
      """
      Error: No themes installed.
      """

  Scenario: Compare three-part WordPress version requirements when installing a theme
    Given a wp-content/themes/example-zero/style.css file:
      """
      /*
      Theme Name: Example Zero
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
      Theme Name: Example Patch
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
      Theme Name: Example Newer
      Version: 1.0.0
      */
      """
    And a wp-content/themes/example-newer/index.php file:
      """
      <?php
      // Silence is golden.
      """
    And a wp-content/mu-plugins/mock-themes-api.php file:
      """
      <?php
      add_action(
          'wp_loaded',
          static function () {
              $GLOBALS['wp_version'] = '6.8.2';
          }
      );
      add_filter(
          'themes_api',
          static function ( $result, $action, $args ) {
              $requires = [
                  'example-zero'  => '6.8.0',
                  'example-patch' => '6.8.1',
                  'example-newer' => '6.8.3',
              ];
              if ( 'theme_information' !== $action || ! isset( $args->slug, $requires[ $args->slug ] ) ) {
                  return $result;
              }
              return (object) [
                  'name'          => $args->slug,
                  'slug'          => $args->slug,
                  'version'       => '1.0.0',
                  'requires'      => $requires[ $args->slug ],
                  'requires_php'  => '5.6',
                  'download_link' => 'https://example.com/' . $args->slug . '.zip',
              ];
          },
          10,
          3
      );
      """

    When I try `wp theme install example-zero`
    Then STDERR should contain:
      """
      Warning: example-zero: Theme already installed.
      """
    And the return code should be 0

    When I try `wp theme install example-patch`
    Then STDERR should contain:
      """
      Warning: example-patch: Theme already installed.
      """
    And the return code should be 0

    When I try `wp theme install example-newer`
    Then STDERR should contain:
      """
      Warning: example-newer: This theme does not work with your version of WordPress. Minimum WordPress requirement is 6.8.3
      """
    And STDERR should contain:
      """
      Error: No themes installed.
      """

  @less-than-php-7.4 @require-wp-5.6
  Scenario: Can't install theme that requires a newer version of PHP
    Given a WP install

    And I try `wp theme install oceanwp`
    Then STDERR should contain:
      """
      Warning: oceanwp: This theme does not work with your version of PHP.
      """

    And STDERR should contain:
      """
      Error: No themes installed.
      """

  Scenario: Install theme using WordPress.org directory URL
    When I run `wp theme install https://wordpress.org/themes/twentytwelve/`
    Then STDOUT should contain:
      """
      Detected WordPress.org themes directory URL, using slug: twentytwelve
      """
    And the return code should be 0

    When I run `wp theme list --name=twentytwelve --field=status`
    Then STDOUT should be:
      """
      inactive
      """

  Scenario: Install and activate theme using WordPress.org directory URL
    When I run `wp theme install https://wordpress.org/themes/twentyeleven/ --activate`
    Then STDOUT should contain:
      """
      Detected WordPress.org themes directory URL, using slug: twentyeleven
      """
    And the return code should be 0

    When I run `wp theme list --name=twentyeleven --field=status`
    Then STDOUT should be:
      """
      active
      """

  Scenario: Install theme from a zip file with a custom --slug
    Given a WP install

    When I run `wp theme install https://downloads.wordpress.org/theme/twentytwelve.zip --slug=my-custom-theme`
    Then STDOUT should contain:
      """
      Renamed 'twentytwelve' to 'my-custom-theme'.
      """
    And STDOUT should contain:
      """
      Theme installed successfully.
      """
    And the wp-content/themes/my-custom-theme directory should exist
    And the return code should be 0

  Scenario: Error when --slug is used with multiple themes
    Given a WP install

    When I try `wp theme install twentytwelve twentyeleven --slug=my-theme`
    Then STDERR should contain:
      """
      Error: The --slug option can only be used when installing a single item.
      """
    And the return code should be 1

  @require-wp-5.5
  Scenario Outline: Install theme from a zip file with an unmet <requirement> requirement using --ignore-requirements
    Given a WP install
    And a requires-theme/style.css file:
      """
      /*
      Theme Name: Requires Theme
      Version: 1.0.0
      <requirement>: 99.0
      */
      """
    And a requires-theme/index.php file:
      """
      <?php
      """
    And a make-zip.php file:
      """
      <?php
      $zip = new ZipArchive();
      $zip->open( 'requires-theme.zip', ZipArchive::CREATE );
      $zip->addFile( 'requires-theme/style.css' );
      $zip->addFile( 'requires-theme/index.php' );
      $zip->close();
      """

    When I run `wp eval-file make-zip.php --skip-wordpress`
    Then the return code should be 0

    When I try `wp theme install requires-theme.zip`
    Then STDERR should contain:
      """
      <message>
      """
    And STDERR should contain:
      """
      however the uploaded theme requires 99.0.
      """
    And STDERR should contain:
      """
      Error: No themes installed.
      """
    And the wp-content/themes/requires-theme directory should not exist
    And the return code should be 1

    When I run `wp theme install requires-theme.zip --ignore-requirements`
    Then STDOUT should contain:
      """
      Theme installed successfully.
      """
    And the wp-content/themes/requires-theme/style.css file should exist

    Examples:
      | requirement       | message                           |
      | Requires at least | Your WordPress version is         |
      | Requires PHP      | The PHP version on your server is |

  @require-wp-5.5
  Scenario: Install invalid theme zip file using --ignore-requirements
    Given a WP install
    And a not-a-theme/index.php file:
      """
      <?php
      """
    And a make-zip.php file:
      """
      <?php
      $zip = new ZipArchive();
      $zip->open( 'not-a-theme.zip', ZipArchive::CREATE );
      $zip->addFile( 'not-a-theme/index.php' );
      $zip->close();
      """

    When I run `wp eval-file make-zip.php --skip-wordpress`
    Then the return code should be 0

    When I try `wp theme install not-a-theme.zip --ignore-requirements`
    Then STDERR should contain:
      """
      Error: No themes installed.
      """
    And the wp-content/themes/not-a-theme directory should not exist
    And the return code should be 1
