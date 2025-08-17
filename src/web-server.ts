import express, { Request, Response, Application } from 'express';
import * as path from 'path';
import multer from 'multer';
import * as fs from 'fs';
import { execFile } from 'child_process';
import { promisify } from 'util';
import { ZigLabel } from './index';

const execFileAsync = promisify(execFile);

const app: Application = express();
const PORT: number = 3000;

// Ensure upload directory exists for multer
fs.mkdirSync('uploads', { recursive: true });
const upload = multer({ dest: 'uploads/' });

// Middleware
app.use(express.json());
app.use(express.static('public'));

// Helper to wrap async handlers and send typed errors
const asyncHandler = (fn: Function) => (req: Request, res: Response, next: Function): void => {
	Promise.resolve(fn(req, res, next)).catch((error: Error) => {
		console.error(error);
		res.status(500).json({ error: 'Internal server error' });
	});
};

// Serve the main HTML page
app.get('/', (req: Request, res: Response): void => {
	res.send(`
<!DOCTYPE html>
<html lang="en">
<head>
	<meta charset="UTF-8">
	<meta name="viewport" content="width=device-width, initial-scale=1.0">
	<title>PDF → 4×6 Label</title>
	<style>
		* { margin: 0; padding: 0; box-sizing: border-box; }
		body { font-family: system-ui, -apple-system, Segoe UI, Roboto, Ubuntu, Cantarell; background: #f5f6fa; min-height: 100vh; padding: 20px; }
		.container { max-width: 720px; margin: 0 auto; background: #fff; border-radius: 16px; padding: 24px; box-shadow: 0 10px 24px rgba(0,0,0,0.08); }
		.header { text-align: center; margin-bottom: 20px; }
		.header h1 { font-size: 1.6rem; color: #222; margin-bottom: 6px; }
		.header p { color: #666; }
		.card { background: #fafbff; border: 1px solid #e8eaf6; border-radius: 12px; padding: 20px; }
		.input-group { margin-bottom: 14px; }
		.input-group label { display: block; margin-bottom: 6px; color: #444; font-weight: 600; }
		.input-group input { width: 100%; padding: 10px; border: 1px solid #e0e0e0; border-radius: 8px; font-size: 16px; }
		.btn { background: #4f46e5; color: #fff; border: none; padding: 12px 18px; border-radius: 10px; cursor: pointer; font-weight: 600; width: 100%; }
		.btn:hover { background: #4338ca; }
		.result { margin-top: 12px; padding: 12px; border-radius: 8px; background: #eef2ff; color: #1e3a8a; border-left: 4px solid #4f46e5; }
		.result.error { background: #fee2e2; color: #991b1b; border-left-color: #ef4444; }
	</style>
</head>
<body>
	<div class="container">
		<div class="header">
			<h1>🖨️ PDF → 4×6 Shipping Label</h1>
			<p>Upload a PDF and download a single-page 4×6 inch portrait PDF.</p>
		</div>
		<div class="card">
			<div class="input-group">
				<label>Upload PDF</label>
				<input type="file" id="pdf-file" accept="application/pdf">
			</div>
			<button class="btn" onclick="uploadAndCrop()">Generate 4×6 PDF</button>
			<div id="crop-result" class="result" style="display:none;"></div>
		</div>
	</div>
	<script>
	async function uploadAndCrop() {
		const input = document.getElementById('pdf-file');
		const result = document.getElementById('crop-result');
		if (!input.files || input.files.length === 0) {
			result.textContent = 'Please choose a PDF file';
			result.className = 'result error';
			result.style.display = 'block';
			return;
		}
		const form = new FormData();
		form.append('pdf', input.files[0]);
		try {
			const resp = await fetch('/api/crop4x6', { method: 'POST', body: form });
			if (!resp.ok) {
				let errText = 'Cropping failed';
				try { const ej = await resp.json(); errText = ej.error || errText; } catch {}
				result.textContent = errText;
				result.className = 'result error';
				result.style.display = 'block';
				return;
			}
			const blob = await resp.blob();
			const url = URL.createObjectURL(blob);
			const a = document.createElement('a');
			a.href = url;
			a.download = (input.files[0].name.replace(/\.pdf$/i, '')) + '-4x6.pdf';
			document.body.appendChild(a);
			a.click();
			a.remove();
			URL.revokeObjectURL(url);
			result.textContent = 'Downloaded 4×6 PDF';
			result.className = 'result';
			result.style.display = 'block';
		} catch (e) {
			result.textContent = e?.message || 'Cropping failed';
			result.className = 'result error';
			result.style.display = 'block';
		}
	}
	</script>
</body>
</html>
	`);
});

// Cropping endpoint: accepts multipart/form-data with field name 'pdf'
app.post('/api/crop4x6', upload.single('pdf'), asyncHandler(async (req: Request, res: Response): Promise<void> => {
	const file = (req as any).file as { path: string; originalname: string } | undefined;
	if (!file) {
		res.status(400).json({ error: 'Missing file' });
		return;
	}

	const inputPath = file.path;
	const outputPath = `${inputPath}-4x6.pdf`;
	try {
		// Prefer the pure MuPDF-backed Zig path when available
		try {
			ZigLabel.make4x6LabelPure(inputPath, outputPath);
		} catch (e) {
			// Fall back to the Zig function that internally shells out to external tools
			ZigLabel.make4x6Label(inputPath, outputPath);
		}

		res.setHeader('Content-Type', 'application/pdf');
		res.setHeader('Content-Disposition', `attachment; filename="${path.parse(file.originalname).name}-4x6.pdf"`);
		res.sendFile(path.resolve(outputPath), () => {
			fs.unlink(inputPath, () => {});
			fs.unlink(outputPath, () => {});
		});
	} catch (e) {
		console.error('Crop failed (zig):', e);
		fs.unlink(inputPath, () => {});
		fs.unlink(outputPath, () => {});
		res.status(500).json({ error: 'Cropping failed. Ensure the Zig library is built; if using fallback, ghostscript (gs) may be required.' });
	}
}));

app.listen(PORT, (): void => {
	console.log(`🌟 Server running at http://localhost:${PORT}`);
}); 