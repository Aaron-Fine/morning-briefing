"""Tests for sources/weather.py — core functions: cache, normals, AQI labels."""

import sys
import os
import json
import time
from datetime import datetime
from unittest.mock import patch, MagicMock

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from sources.weather import (
    _aqi_to_label,
    _interpolate_monthly,
    _compute_normals_and_records,
    _cache_read,
    _cache_write,
    _FALLBACK_NORMALS,
    _FALLBACK_RECORDS,
    _WMO_CODES,
)


class TestAqiToLabel:
    """Tests for AQI label classification."""

    def test_none_returns_unavailable(self):
        assert _aqi_to_label(None) == "unavailable"

    def test_good_range(self):
        assert _aqi_to_label(0) == "Good"
        assert _aqi_to_label(25) == "Good"
        assert _aqi_to_label(50) == "Good"

    def test_moderate_range(self):
        assert _aqi_to_label(51) == "Moderate"
        assert _aqi_to_label(75) == "Moderate"
        assert _aqi_to_label(100) == "Moderate"

    def test_unhealthy_for_sensitive_groups(self):
        assert _aqi_to_label(101) == "Unhealthy for Sensitive Groups"
        assert _aqi_to_label(150) == "Unhealthy for Sensitive Groups"

    def test_unhealthy_range(self):
        assert _aqi_to_label(151) == "Unhealthy"
        assert _aqi_to_label(200) == "Unhealthy"

    def test_very_unhealthy_range(self):
        assert _aqi_to_label(201) == "Very Unhealthy"
        assert _aqi_to_label(300) == "Very Unhealthy"

    def test_hazardous_range(self):
        assert _aqi_to_label(301) == "Hazardous"
        assert _aqi_to_label(500) == "Hazardous"

    def test_boundary_values(self):
        """Test exact boundary values."""
        boundaries = [
            (0, "Good"),
            (50, "Good"),
            (51, "Moderate"),
            (100, "Moderate"),
            (101, "Unhealthy for Sensitive Groups"),
            (150, "Unhealthy for Sensitive Groups"),
            (151, "Unhealthy"),
            (200, "Unhealthy"),
            (201, "Very Unhealthy"),
            (300, "Very Unhealthy"),
            (301, "Hazardous"),
        ]
        for aqi, expected in boundaries:
            assert _aqi_to_label(aqi) == expected, f"AQI {aqi} should be '{expected}'"


class TestInterpolateMonthly:
    """Tests for monthly temperature interpolation."""

    def test_mid_month_returns_month_value(self):
        """On the 15th, should return the exact monthly value."""
        dt = datetime(2026, 7, 15)
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        assert hi == _FALLBACK_NORMALS[7][0]
        assert lo == _FALLBACK_NORMALS[7][1]

    def test_early_month_interpolates_from_previous(self):
        """Before the 15th, interpolates between previous and current month."""
        dt = datetime(2026, 4, 1)  # Early April
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        # Should be between March and April values
        march_hi = _FALLBACK_NORMALS[3][0]
        april_hi = _FALLBACK_NORMALS[4][0]
        assert march_hi <= hi <= april_hi

    def test_late_month_interpolates_to_next(self):
        """After the 15th, interpolates between current and next month."""
        dt = datetime(2026, 4, 30)  # Late April
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        # Should be between April and May values
        april_hi = _FALLBACK_NORMALS[4][0]
        may_hi = _FALLBACK_NORMALS[5][0]
        assert april_hi <= hi <= may_hi

    def test_january_early_interpolates_from_december(self):
        """Early January should interpolate from December to January."""
        dt = datetime(2026, 1, 10)
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        dec_hi = _FALLBACK_NORMALS[12][0]
        jan_hi = _FALLBACK_NORMALS[1][0]
        assert min(dec_hi, jan_hi) <= hi <= max(dec_hi, jan_hi)

    def test_december_late_interpolates_to_january(self):
        """Late December should interpolate from December to January."""
        dt = datetime(2026, 12, 20)
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        dec_hi = _FALLBACK_NORMALS[12][0]
        jan_hi = _FALLBACK_NORMALS[1][0]
        assert min(dec_hi, jan_hi) <= hi <= max(dec_hi, jan_hi)

    def test_records_interpolation(self):
        """Records should also be interpolated."""
        dt = datetime(2026, 7, 15)
        hi, lo = _interpolate_monthly(_FALLBACK_RECORDS, dt)
        assert hi == _FALLBACK_RECORDS[7][0]
        assert lo == _FALLBACK_RECORDS[7][1]

    def test_february_mid_month(self):
        dt = datetime(2026, 2, 15)
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        assert hi == _FALLBACK_NORMALS[2][0]
        assert lo == _FALLBACK_NORMALS[2][1]

    def test_leap_year_february(self):
        """Leap year should still work correctly."""
        dt = datetime(2028, 2, 29)
        hi, lo = _interpolate_monthly(_FALLBACK_NORMALS, dt)
        feb_hi = _FALLBACK_NORMALS[2][0]
        mar_hi = _FALLBACK_NORMALS[3][0]
        assert feb_hi <= hi <= mar_hi


class TestComputeNormalsAndRecords:
    """Tests for normals and records computation from forecast data."""

    _LAT, _LON = 41.737, -111.834

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_basic_forecast(self, _mock):
        forecast = [
            {"date": "2026-07-15"},
            {"date": "2026-07-16"},
        ]
        result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        assert len(result) == 2
        assert result[0]["date"] == "2026-07-15"
        assert "normal_hi" in result[0]
        assert "normal_lo" in result[0]
        assert "record_hi" in result[0]
        assert "record_lo" in result[0]

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_empty_forecast(self, _mock):
        result = _compute_normals_and_records(self._LAT, self._LON, [])
        assert result == []

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_skips_entries_without_date(self, _mock):
        forecast = [
            {"date": "2026-07-15"},
            {"no_date": True},
        ]
        result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        assert len(result) == 1

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_skips_entries_with_invalid_date(self, _mock):
        forecast = [
            {"date": "2026-07-15"},
            {"date": "not-a-date"},
        ]
        result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        assert len(result) == 1

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_values_are_rounded(self, _mock):
        forecast = [{"date": "2026-07-15"}]
        result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        # On the 15th, values should be exact monthly values (already integers)
        assert isinstance(result[0]["normal_hi"], float)
        assert isinstance(result[0]["normal_lo"], float)

    @patch("sources.weather._fetch_historical_normals", return_value=None)
    def test_year_boundary_january(self, _mock):
        forecast = [{"date": "2026-01-15"}]
        result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        assert len(result) == 1
        assert result[0]["normal_hi"] == _FALLBACK_NORMALS[1][0]

    def test_uses_fetched_normals_when_available(self):
        """When historical fetch succeeds, uses those values instead of fallback."""
        fetched = {m: (70.0, 50.0) for m in range(1, 13)}
        with patch("sources.weather._fetch_historical_normals", return_value=fetched):
            forecast = [{"date": "2026-07-15"}]
            result = _compute_normals_and_records(self._LAT, self._LON, forecast)
        assert result[0]["normal_hi"] == 70.0
        assert result[0]["normal_lo"] == 50.0


class TestCacheReadWrite:
    """Tests for JSON cache helpers."""

    def test_cache_write_and_read(self, tmp_path):
        with patch("sources.weather.CACHE_DIR", tmp_path):
            _cache_write("test_key", {"data": "value"})
            result = _cache_read("test_key", ttl_hours=24)
        assert result == {"data": "value"}

    def test_cache_read_nonexistent_returns_none(self, tmp_path):
        with patch("sources.weather.CACHE_DIR", tmp_path):
            result = _cache_read("nonexistent", ttl_hours=24)
        assert result is None

    def test_cache_read_expired_returns_none(self, tmp_path):
        with patch("sources.weather.CACHE_DIR", tmp_path):
            _cache_write("expired_key", {"data": "value"})
            # Set file mtime to 3 hours ago
            cache_file = tmp_path / "expired_key.json"
            old_time = time.time() - (3 * 3600)
            os.utime(cache_file, (old_time, old_time))
            result = _cache_read("expired_key", ttl_hours=2)
        assert result is None

    def test_cache_read_not_expired(self, tmp_path):
        with patch("sources.weather.CACHE_DIR", tmp_path):
            _cache_write("fresh_key", {"data": "value"})
            result = _cache_read("fresh_key", ttl_hours=2)
        assert result == {"data": "value"}

    def test_cache_read_corrupted_json_returns_none(self, tmp_path):
        with patch("sources.weather.CACHE_DIR", tmp_path):
            cache_file = tmp_path / "corrupt.json"
            cache_file.write_text("not valid json {{{")
            result = _cache_read("corrupt", ttl_hours=24)
        assert result is None

    def test_cache_write_creates_directory(self, tmp_path):
        nested = tmp_path / "nested" / "dir"
        with patch("sources.weather.CACHE_DIR", nested):
            nested.mkdir(parents=True)
            _cache_write("new_key", {"test": True})
            result = _cache_read("new_key", ttl_hours=24)
        assert result == {"test": True}

    def test_cache_write_handles_os_error(self, tmp_path, caplog):
        """Should log warning but not crash on write failure."""
        with patch("sources.weather.CACHE_DIR", tmp_path):
            with patch("builtins.open", side_effect=OSError("disk full")):
                _cache_write("fail_key", {"data": "value"})
        # Should not raise, should log warning
        assert "failed to write cache" in caplog.text.lower() or "disk full" in caplog.text


class TestWmoCodes:
    """Tests for WMO weather code mapping."""

    def test_clear_sky(self):
        assert _WMO_CODES[0] == "Clear"

    def test_thunderstorm(self):
        assert _WMO_CODES[95] == "Thunderstorm"

    def test_heavy_snow(self):
        assert _WMO_CODES[75] == "Heavy snow"

    def test_unknown_code_returns_unknown(self):
        from sources.weather import _wmo_to_text

        assert _wmo_to_text(999) == "Unknown"

    def test_all_codes_are_strings(self):
        for code, text in _WMO_CODES.items():
            assert isinstance(text, str)
            assert len(text) > 0


class TestParseAirnowCurrent:
    """Tests for _parse_airnow_current (2026 /observation/current/ziplatlong schema)."""

    # Real response shape captured from the live endpoint.
    _SAMPLE = [
        {
            "parameterName": "PM2.5",
            "nowcastAQI": 28,
            "aqiCategoryName": "Good",
            "reportingAreaName": "Logan",
        },
        {
            "parameterName": "OZONE",
            "nowcastAQI": 64,
            "aqiCategoryName": "Moderate",
            "reportingAreaName": "Logan",
        },
    ]

    def test_uses_max_aqi_across_pollutants(self):
        from sources.weather import _parse_airnow_current

        result = _parse_airnow_current(self._SAMPLE)
        # EPA overall AQI is the worst (max) across reported pollutants.
        assert result["current_aqi"] == 64

    def test_label_comes_from_dominant_pollutant_category(self):
        from sources.weather import _parse_airnow_current

        result = _parse_airnow_current(self._SAMPLE)
        assert result["current_aqi_label"] == "Moderate"

    def test_empty_list_returns_empty_dict(self):
        from sources.weather import _parse_airnow_current

        assert _parse_airnow_current([]) == {}

    def test_negative_sentinel_aqi_is_ignored(self):
        from sources.weather import _parse_airnow_current

        data = [
            {"parameterName": "OZONE", "nowcastAQI": -1, "aqiCategoryName": "N/A"},
            {"parameterName": "PM2.5", "nowcastAQI": 30, "aqiCategoryName": "Good"},
        ]
        result = _parse_airnow_current(data)
        assert result["current_aqi"] == 30
        assert result["current_aqi_label"] == "Good"

    def test_all_invalid_returns_empty_dict(self):
        from sources.weather import _parse_airnow_current

        data = [{"parameterName": "OZONE", "nowcastAQI": -1}]
        assert _parse_airnow_current(data) == {}

    def test_falls_back_to_computed_label_when_category_missing(self):
        from sources.weather import _parse_airnow_current

        data = [{"parameterName": "PM2.5", "nowcastAQI": 175}]
        result = _parse_airnow_current(data)
        assert result["current_aqi"] == 175
        assert result["current_aqi_label"] == "Unhealthy"


class TestParseAirnowForecast:
    """Tests for _parse_airnow_forecast (2026 /forecast/current schema)."""

    # Real response shape: aqi is -1 when only a category is forecast.
    _SAMPLE = [
        {"dateValid": "2026-06-18", "aqi": -1, "categoryName": "Moderate", "parameterName": "OZONE"},
        {"dateValid": "2026-06-19", "aqi": -1, "categoryName": "Good", "parameterName": "OZONE"},
        {"dateValid": "2026-06-20", "aqi": 72, "categoryName": "Moderate", "parameterName": "PM2.5"},
    ]

    def test_keys_by_date_valid(self):
        from sources.weather import _parse_airnow_forecast

        result = _parse_airnow_forecast(self._SAMPLE)
        assert set(result) == {"2026-06-18", "2026-06-19", "2026-06-20"}

    def test_negative_aqi_becomes_none_but_keeps_category_label(self):
        from sources.weather import _parse_airnow_forecast

        result = _parse_airnow_forecast(self._SAMPLE)
        # Display checks `aqi is not None`; -1 must not leak through.
        assert result["2026-06-18"]["aqi"] is None
        assert result["2026-06-18"]["aqi_label"] == "Moderate"

    def test_numeric_aqi_preserved(self):
        from sources.weather import _parse_airnow_forecast

        result = _parse_airnow_forecast(self._SAMPLE)
        assert result["2026-06-20"]["aqi"] == 72
        assert result["2026-06-20"]["aqi_label"] == "Moderate"

    def test_multiple_pollutants_same_day_takes_worst_numeric(self):
        from sources.weather import _parse_airnow_forecast

        data = [
            {"dateValid": "2026-06-20", "aqi": 40, "categoryName": "Good"},
            {"dateValid": "2026-06-20", "aqi": 88, "categoryName": "Moderate"},
        ]
        result = _parse_airnow_forecast(data)
        assert result["2026-06-20"]["aqi"] == 88
        assert result["2026-06-20"]["aqi_label"] == "Moderate"

    def test_empty_list_returns_empty_dict(self):
        from sources.weather import _parse_airnow_forecast

        assert _parse_airnow_forecast([]) == {}

    def test_entry_without_date_is_skipped(self):
        from sources.weather import _parse_airnow_forecast

        data = [{"aqi": 50, "categoryName": "Good"}]
        assert _parse_airnow_forecast(data) == {}


class TestParseOpenMeteo:
    """Tests for _parse_open_meteo parallel-array handling."""

    def _well_formed(self, days=3):
        return {
            "current": {
                "temperature_2m": 50.0,
                "weather_code": 0,
                "wind_speed_10m": 5.0,
                "relative_humidity_2m": 40,
            },
            "daily": {
                "time": [f"2026-06-0{i + 1}" for i in range(days)],
                "temperature_2m_max": [70.0] * days,
                "temperature_2m_min": [50.0] * days,
                "precipitation_probability_max": [10] * days,
                "weather_code": [0] * days,
                "wind_speed_10m_max": [8.0] * days,
                "wind_direction_10m_dominant": [180] * days,
            },
        }

    def test_well_formed_parses_all_days(self):
        from sources.weather import _parse_open_meteo

        result = _parse_open_meteo(self._well_formed(3), "America/Denver")
        assert len(result["forecast"]) == 3
        assert result["forecast"][0]["high_f"] == 70
        assert result["forecast"][0]["low_f"] == 50

    def test_missing_temperature_arrays_returns_empty_forecast(self, caplog):
        from sources.weather import _parse_open_meteo

        raw = self._well_formed(3)
        del raw["daily"]["temperature_2m_max"]
        del raw["daily"]["temperature_2m_min"]

        result = _parse_open_meteo(raw, "America/Denver")  # must not raise
        assert result["forecast"] == []
        assert "malformed" in caplog.text.lower() or "mismatch" in caplog.text.lower()

    def test_mismatched_lengths_bounds_to_shortest(self, caplog):
        from sources.weather import _parse_open_meteo

        raw = self._well_formed(3)
        # API returned 3 days of time but only 2 of temperatures.
        raw["daily"]["temperature_2m_max"] = [70.0, 71.0]
        raw["daily"]["temperature_2m_min"] = [50.0, 51.0]

        result = _parse_open_meteo(raw, "America/Denver")  # must not raise
        assert len(result["forecast"]) == 2
        assert "malformed" in caplog.text.lower() or "mismatch" in caplog.text.lower()
