extends ValdornTestSuite

## Regression tests for ValdornTestSuite assertion helpers.


func test_assert_approx_fails_on_nan() -> void:
	var probe := ValdornTestSuite.new()
	probe.assert_approx(NAN, 3.0)
	assert_true(probe.has_failures(), "assert_approx(NAN, 3.0) must fail")

	probe.clear_failures()
	probe.assert_approx(3.0, NAN)
	assert_true(probe.has_failures(), "assert_approx(3.0, NAN) must fail")

	probe.clear_failures()
	probe.assert_approx(3.0005, 3.0, 0.001)
	assert_false(probe.has_failures(), "assert_approx should pass within epsilon")
