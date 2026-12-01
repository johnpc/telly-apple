Feature: App Launch
  As a first-time user
  I want a clear welcome screen
  So that I know how to start watching

  Scenario: Shows the welcome screen on first launch
    Given the app is launched
    Then I should see the welcome screen
    And I should see a prompt to add a playlist

  Scenario: Add playlist opens the wizard and Cancel returns to the welcome screen
    Given the app is launched
    When I tap Add playlist
    Then I should see the add-playlist wizard
    When I cancel the wizard
    Then I should see the welcome screen

  @ios
  Scenario: A playlist URL that cannot be loaded names the reason
    Given the app is launched
    When I tap Add playlist
    And I choose the M3U playlist type
    And I enter the playlist URL "http://127.0.0.1:9/playlist.m3u"
    Then I should see the load failure "Couldn’t reach the server"
