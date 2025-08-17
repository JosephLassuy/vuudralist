import * as koffi from 'koffi';
import * as path from 'path';
import { ZigLabelLibrary } from './types';

// Path to the compiled Zig library
const libPath = path.join(__dirname, '..', 'zig-out', 'lib', 'libzigmath.so');

// Load the Zig library
const lib = koffi.load(libPath);

// Define function signatures and load them
const zigLabel: ZigLabelLibrary = {
	// PDF helper functions
	make_4x6_label: lib.func('make_4x6_label', 'int', ['str', 'str']),
	make_4x6_label_pure: lib.func('make_4x6_label_pure', 'int', ['str', 'str'])
};

// Wrapper class for easier usage with TypeScript
export class ZigLabel {
	static make4x6LabelPure(inputPath: string, outputPath: string): void {
		const rc = zigLabel.make_4x6_label_pure(inputPath, outputPath);
		if (rc !== 0) {
			throw new Error('make_4x6_label_pure failed');
		}
	}

	static make4x6Label(inputPath: string, outputPath: string): void {
		const rc = zigLabel.make_4x6_label(inputPath, outputPath);
		if (rc !== 0) {
			throw new Error('make_4x6_label failed');
		}
	}
}

// Export for use in other modules
export default ZigLabel;