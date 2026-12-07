"Disables the Bloc error handlers, as in the image that produced the paper's results.
Bloc catches errors in layout and drawing to keep the UI alive: it opens a debugger or
draws a red error element instead. In a fuzzing campaign the error has to reach Mate, so
that the input counts as invalid, instead of being hidden by Bloc.

Each patch replaces a fragment of the loaded method and fails if the fragment is not found,
so a change in Bloc stops the build instead of leaving a handler active."

| patch |
patch := [ :class :selector :old :new |
	| source fragment |
	"The image keeps sources with CR line endings and this file has LF: compare both with LF."
	source := (class >> selector) sourceCode withUnixLineEndings.
	fragment := old withUnixLineEndings.
	(source includesSubstring: fragment) ifFalse: [
		Error signal: 'Bloc patch: ', class name, '>>', selector, ' does not contain the expected code' ].
	class
		compile: (source copyReplaceAll: fragment with: new withUnixLineEndings)
		classified: (class >> selector) protocolName.
	('Patched ', class name, '>>', selector) traceCr ].

"Layout errors are passed on instead of opening a debugger."
patch
	value: BlSpace
	value: #doLayout
	value: '[ layoutError debug ] ensure: [ layoutError := nil ]'
	value: 'layoutError pass'.

"No drawing nor layout error handler."
patch
	value: BlElement
	value: #defaultErrorHandler
	value: 'BlDrawingErrorHandler new.
		BlLayoutErrorHandler new'
	value: ''.

"Layout and measure run without the error handler."
patch
	value: BlElement
	value: #applyLayoutIn:context:
	value: 'self errorHandler
		with: self
		do: [
				self
					applyLayoutSafelyIn: aBlBounds
					context: aBlElementBoundsUpdateContext ]
		failed: [
				self
					applyLayoutThatFailedIn: aBlBounds
					context: aBlElementBoundsUpdateContext ]'
	value: 'self
		applyLayoutSafelyIn: aBlBounds
		context: aBlElementBoundsUpdateContext'.

patch
	value: BlElement
	value: #measure:
	value: 'self errorHandler
		with: self
		do: [ self measureSafely: anExtentMeasurementSpec ]
		failed: [ self measureThatFailed: anExtentMeasurementSpec ].'
	value: 'self measureSafely: anExtentMeasurementSpec.'.

