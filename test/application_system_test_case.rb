require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Default to rack_test (no browser required). JS-dependent tests in later
  # stories can opt in with `driven_by :selenium, using: :headless_chrome` once
  # the environment has a browser available.
  driven_by :rack_test
end
