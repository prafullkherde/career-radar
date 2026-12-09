import unittest

import career_radar


class CareerRadarTest(unittest.TestCase):
    def test_linkedin_search_url_is_public_search(self):
        url = career_radar.linkedin_search_url("Solution Architect", "India")
        self.assertTrue(url.startswith("https://www.linkedin.com/jobs/search/"))
        self.assertIn("keywords=Solution+Architect", url)
        self.assertIn("location=India", url)

    def test_naukri_status_requires_authorized_api(self):
        url = career_radar.naukri_search_url("Solution Architect", "India")
        self.assertTrue(url.startswith("https://www.naukri.com/"))
        self.assertEqual(career_radar.resume_status()["naukri_update"], "blocked_no_authorized_api")

    def test_relevant_filter(self):
        self.assertTrue(career_radar.relevant("Senior Solution Architect"))
        self.assertFalse(career_radar.relevant("QA automation engineer"))


if __name__ == "__main__":
    unittest.main()
