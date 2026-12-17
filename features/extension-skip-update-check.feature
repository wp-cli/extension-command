Feature: Skip remote update checks when listing extensions without update fields

  Scenario: Plugin and theme list skip update API calls unless update fields or filters are requested
    Given a WP install
    And a wp-content/mu-plugins/track-update-http.php file:
      """
      <?php
      add_filter(
          'pre_http_request',
          static function ( $pre, $args, $url ) {
              if ( false !== strpos( $url, 'api.wordpress.org' ) ) {
                  // Ignore Core's admin_init and load-{plugins,themes}.php page-load checks
                  // so this test verifies CommandWithUpgrade::_list() independently of wp-cli/wp-cli#6525.
                  if ( ! doing_action( 'admin_init' ) && ! doing_action( 'load-plugins.php' ) && ! doing_action( 'load-themes.php' ) ) {
                      WP_CLI::warning( 'UPDATE_HTTP_CALLED: ' . $url );
                  }
                  return [
                      'headers'  => [],
                      'body'     => json_encode( [ 'plugins' => [], 'themes' => [], 'translations' => [], 'no_update' => [] ] ),
                      'response' => [ 'code' => 200, 'message' => 'OK' ],
                      'cookies'  => [],
                      'filename' => null,
                  ];
              }
              return $pre;
          },
          10,
          3
      );
      """

    # Listing only non-update fields or count must not trigger remote api.wordpress.org update checks
    When I run `wp plugin list --field=name`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp plugin list --fields=name,status,version --format=json`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp plugin list --format=count`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp plugin list --fields=update --format=count`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp plugin list --fields=name,update --skip-update-check`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    # Simulate a WordPress < 5.5 (or empty no_update) update_themes transient: local-only theme list must still skip themes_api()
    When I run `wp eval '$t = (object) [ "last_checked" => time(), "checked" => [ wp_get_theme()->get_stylesheet() => wp_get_theme()->get( "Version" ) ], "response" => [] ]; set_site_transient( "update_themes", $t );'`
    And I run `wp theme list --field=name`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    When I run `wp theme list --fields=update --format=count`
    Then STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    # Cached no_update version validation still runs with --skip-update-check without remote HTTP calls
    When I run `wp eval '$slug = wp_get_theme()->get_stylesheet(); $t = (object) [ "last_checked" => time(), "checked" => [ $slug => "99.0" ], "response" => [], "no_update" => [ $slug => [ "new_version" => "1.0" ] ] ]; set_site_transient( "update_themes", $t );'`
    And I run `wp theme list --fields=name,update --skip-update-check`
    Then STDOUT should contain:
      """
      version higher than expected
      """
    And STDERR should not contain:
      """
      UPDATE_HTTP_CALLED
      """

    # Requesting an update-dependent field still performs the update check
    When I try `wp plugin list --fields=name,update`
    Then the return code should be 0
    And STDERR should contain:
      """
      plugins/update-check/
      """

    When I try `wp theme list --fields=name,update`
    Then the return code should be 0
    And STDERR should contain:
      """
      themes/update-check/
      """

    # Filtering by update status still performs the update check
    When I try `wp plugin list --field=name --update=available`
    Then the return code should be 0
    And STDERR should contain:
      """
      plugins/update-check/
      """
