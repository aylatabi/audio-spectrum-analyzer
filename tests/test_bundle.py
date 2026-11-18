from pathlib import Path
import hashlib
import unittest

ROOT=Path(__file__).resolve().parents[1]
class TestBundle(unittest.TestCase):
    def test_all_required_sources(self):
        for file in ["rtl/integration/nexys_fft_vga_top.sv", "rtl/integration/fft_vga_frame_buffer.sv",
            "rtl/ayla/spectrum_processor.v","rtl/fritz/fft_live_pipeline.sv",
            "reference/pcm_937hz_512.mem","constraints/nexys_a7_fft_vga_tone.xdc"]:
            self.assertTrue((ROOT/file).is_file(), file)
    def test_sam_is_incomplete(self):
        text=(ROOT/"rtl/sam_snapshot/cic.v").read_text()
        self.assertNotIn("cic_integrate",text)
    def test_vga_input_contract(self):
        text=(ROOT/"rtl/ayla/spectrum_processor.v").read_text()
        for name in ("frame_ready", "frame_ack", "rd_addr", "rd_re", "rd_im", "bar_rd_height"):
            self.assertIn(name,text)
    def test_fft_scaling(self):
        s=(ROOT/"rtl/fritz/fft_live_pipeline.sv").read_text()
        self.assertIn("24'h02AAAB",s)
    def test_tone_512_samples(self):
        self.assertEqual(len((ROOT/"reference/pcm_937hz_512.mem").read_text().splitlines()),512)
    def test_constraints_are_unique(self):
        txt=(ROOT/"constraints/nexys_a7_fft_vga_tone.xdc").read_text()
        import re
        pins=re.findall(r"PACKAGE_PIN\s+(\w+)",txt)
        self.assertEqual(len(pins),len(set(pins)))
        self.assertIn("uart_txd_out",txt)

if __name__=='__main__': unittest.main()
