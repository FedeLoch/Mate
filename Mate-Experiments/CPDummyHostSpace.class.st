"
I am a host space without window that renders into a Cairo surface, for UmeBlocRender.
Copied from CairoPlugin-Tests (tesonep/CairoPlugin, commit 499d71a).
"
Class {
	#name : 'CPDummyHostSpace',
	#superclass : 'BlHostSpace',
	#instVars : [
		'logicalSize',
		'physicalSize',
		'surface'
	],
	#category : 'Mate-Experiments',
	#package : 'Mate-Experiments'
}

{ #category : 'rendering' }
CPDummyHostSpace >> lockSurfaceFor: logicalDamagedRectangle scaleFactor: scaleFactor during: aBlock [

	| physicalDamagedRectangle damagedSurface |

	physicalDamagedRectangle := logicalDamagedRectangle intersect: (0@0 corner: logicalSize asPoint) ifNone: [ ^ self ].
	physicalDamagedRectangle := physicalDamagedRectangle scaleBy: scaleFactor.
	
	damagedSurface := AeCairoImageSurface extent: physicalDamagedRectangle extent.
	
	renderer
		renderWith: aBlock
		pixels: damagedSurface data
		stride: damagedSurface stride
		physicalRectangle: physicalDamagedRectangle
		logicalRectangle: logicalDamagedRectangle.
	
	damagedSurface markDirty.
	damagedSurface deviceScaleX: 1.0 y: 1.0. 

	surface newContextDo: [:aCairoContext | 
		aCairoContext sourceSurface: damagedSurface x: physicalDamagedRectangle origin x y: physicalDamagedRectangle origin y. 
		aCairoContext setOperatorSource.
		aCairoContext rectangle: physicalDamagedRectangle.
		aCairoContext fill].
]

{ #category : 'host space - geometry' }
CPDummyHostSpace >> logicalSize [
	
	^ logicalSize ifNil: [ BlLogicalDisplaySize width: 700 height: 500 ]
]

{ #category : 'host space - geometry' }
CPDummyHostSpace >> physicalSize [
	
	^ physicalSize
]

{ #category : 'accessing' }
CPDummyHostSpace >> surface [
	^ surface
]

{ #category : 'host space - geometry' }
CPDummyHostSpace >> windowExtent: anExtent [

	logicalSize := BlLogicalDisplaySize fromPoint: anExtent.
	physicalSize := logicalSize asPhysical: 2.
	
	surface := AeCairoImageSurface extent: physicalSize asPoint.
]
