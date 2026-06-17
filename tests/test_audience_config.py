"""audience.yaml loading + editorial-key derivation (PR-B)."""

import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from morning_digest.config import load_config, _derive_editorial_keys


def test_audience_yaml_is_merged_into_config():
    config = load_config()
    assert "interests" in config, "audience.yaml not merged"
    assert config["voice"]["analytical_rules"].startswith("ANALYTICAL VOICE")
    assert config["owner"] == "Aaron"
    # location moved here from sources.yaml (Task 3) — merged view unchanged
    assert config["location"]["city"] == "Logan"


def test_editorial_keys_derived_from_interests():
    config = load_config()
    glance = config["cross_domain"]["at_a_glance"]
    assert glance["primary_tags"] == ["war", "ai", "defense"]
    assert glance["primary_domain_tags"] == {
        "geopolitics_events": "war",
        "ai_tech": "ai",
        "defense_space": "defense",
    }
    anomaly = config["anomaly"]
    assert anomaly["primary_tags"] == ["war", "ai", "defense"]
    assert anomaly["tertiary_tags"] == ["local", "science", "tech"]
    # consumed as a set by anomaly's source-absence check; order-insensitive
    assert set(anomaly["primary_domains"]) == {
        "geopolitics_events",
        "ai_tech",
        "defense_space",
    }
    assert "war" in anomaly["primary_headline_keywords"]


def test_no_in_code_priority_tag_defaults_remain():
    import cross_domain.parse as parse
    import stages.anomaly as anomaly

    for name in ("_DEFAULT_PRIMARY_GLANCE_TAGS", "_DEFAULT_PRIMARY_DOMAIN_TAGS"):
        assert not hasattr(parse, name), f"{name} still hardcoded in parse.py"
    for name in (
        "_DEFAULT_PRIMARY_TAGS",
        "_DEFAULT_TERTIARY_TAGS",
        "_DEFAULT_PRIMARY_DOMAINS",
        "_DEFAULT_PRIMARY_HEADLINE_KEYWORDS",
    ):
        assert not hasattr(anomaly, name), f"{name} still hardcoded in anomaly.py"


def test_explicit_config_beats_derivation():
    # if pipeline.yaml ever sets primary_tags explicitly, derivation must not clobber it
    merged = {
        "interests": {"primary": [{"tag": "war", "desk": "geopolitics_events"}]},
        "cross_domain": {"at_a_glance": {"primary_tags": ["econ"]}},
    }
    out = _derive_editorial_keys(merged)
    assert out["cross_domain"]["at_a_glance"]["primary_tags"] == ["econ"]
