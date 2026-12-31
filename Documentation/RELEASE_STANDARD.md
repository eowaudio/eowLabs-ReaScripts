# eowLabs release standard

Every public version must have a concise, non-empty changelog. For the initial release, summarize shipped features. For subsequent releases, describe only changes since the preceding public version.

1. Maintain each utility's full release history in Documentation/<utility>/CHANGELOG.md. Use a heading of the form "## VERSION — YYYY-MM-DD" and plain-text bullet points under it. Use Added, Changed, Fixed, Removed, Security, or Compatibility labels when useful.
2. Copy the current version's bullets exactly to the script's @changelog metadata (not the whole development history).
3. Run python3 tools/generate_index.py to populate index.xml from the current package headers. Preserve previous public versions only when their tagged download URLs remain available. Use immutable version-specific download URLs.
4. Include the same current-version bullets in the draft GitHub release notes. Keep the product changelog in the manual release ZIP.
5. Run python3 tools/validate_index.py before publishing. The GitHub validation workflow also runs this check; it rejects missing or inconsistent notes and validates current source checksums.
6. Verify a ReaPack install/update report before public release. Do not reuse a published version for changed source files; choose a new version when shipping changes after release.
