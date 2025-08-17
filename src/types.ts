// FFI type definitions using Koffi
export interface ZigLabelLibrary {
	make_4x6_label: (input_path: string, output_path: string) => number;
	make_4x6_label_pure: (input_path: string, output_path: string) => number;
}
