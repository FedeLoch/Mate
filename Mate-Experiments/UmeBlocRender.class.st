"
I render a Bloc element off screen with the Alexandrie renderer: the benchmark of the Bloc experiments.
Copied from CairoPlugin-Tests (tesonep/CairoPlugin, commit 499d71a), which is a private repository, so that the experiments load from public repositories only.
"
Class {
	#name : 'UmeBlocRender',
	#superclass : 'Object',
	#category : 'Mate-Experiments',
	#package : 'Mate-Experiments'
}

{ #category : 'rendering' }
UmeBlocRender class >> render: anElement [

	^ self render: anElement with: BARenderer new
]

{ #category : 'rendering' }
UmeBlocRender class >> render: anElement with: renderer [

	| hostSpace space |
	
	hostSpace := CPDummyHostSpace new
		             renderer: renderer;
		             yourself.

	space := BlSpace new.
	space extent: 300 @ 300.
	hostSpace space: space.
	space hostSpace: hostSpace.
	space invalidateAll.
	space hostSpace initializeRenderer.

	space root addChild: anElement.

	space doLayout.
	space render.

	^ hostSpace surface
]

