import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

import career_radar
from connectors import linkedin, naukri


class CareerRadarTest(unittest.TestCase):
    def test_linkedin_search_url_is_public_search(self):
        url = linkedin.public_search_url("Solution Architect", "India")
        self.assertTrue(url.startswith("https://www.linkedin.com/jobs/search/"))
        self.assertIn("keywords=Solution+Architect", url)
        self.assertIn("location=India", url)

    def test_naukri_status_requires_authorized_api(self):
        url = naukri.public_search_url("Solution Architect", "India")
        self.assertTrue(url.startswith("https://www.naukri.com/"))
        self.assertEqual(naukri.integration_status("Architect", "India")["resume_update"], "blocked_no_authorized_api")

    def test_relevant_filter(self):
        self.assertTrue(career_radar.relevant("Senior Solution Architect"))
        self.assertFalse(career_radar.relevant("QA automation engineer"))

    def test_linkedin_run_does_not_fabricate_results(self):
        with TemporaryDirectory() as directory:
            result = linkedin.run_search(
                output_dir=Path(directory),
                fetch_live=False,
            )
            files = list(Path(directory).glob("*.json"))
            self.assertEqual(len(files), 1)
            self.assertEqual(result["status"], "no_public_results")
            self.assertEqual(result["jobs"], [])

    def test_linkedin_sample_is_opt_in(self):
        result = linkedin.run_search(include_sample=True, fetch_live=False)
        self.assertEqual(result["status"], "sample_fallback")
        self.assertTrue(result["jobs"][0]["is_sample"])

    def test_naukri_run_reports_blockers_without_login(self):
        with TemporaryDirectory() as directory:
            result = naukri.run_authorization_check(output_dir=Path(directory))
            self.assertEqual(result["status"], "blocked")
            self.assertFalse(result["browser_login_used"])
            self.assertFalse(result["resume_uploaded"])
            self.assertEqual(len(list(Path(directory).glob("*.json"))), 1)


if __name__ == "__main__":
    unittest.main()
