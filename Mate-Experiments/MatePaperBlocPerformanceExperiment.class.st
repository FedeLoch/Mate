Class {
	#name : 'MatePaperBlocPerformanceExperiment',
	#superclass : 'MatePaperBlocExperiment',
	#category : 'Mate-Experiments',
	#package : 'Mate-Experiments'
}

{ #category : 'running' }
MatePaperBlocPerformanceExperiment >> diffBetween: currentResult and: result [

	^ result keys inject: Dictionary new into: [ :diff :key | | value |
		value := result at: key.
		currentResult at: key ifPresent: [ | currentValue |
			currentValue := currentResult at: key.
			(currentValue < value) ifTrue: [ 
				diff at: key put: (value - currentValue)
			] ] ifAbsent: [ diff at: key put: value ].
		diff
	]
]

{ #category : 'running' }
MatePaperBlocPerformanceExperiment >> evalConfiguration: conf condition: condition [

	| analyzer currentResult invalids cases isError iterations initialMilliseconds errors maxTime maxCase |

	invalids := 0.
	analyzer := PBAnalyzer new profilers: { PBAMethodProfiler new }.
	cases := OrderedCollection new.
	iterations := 0.
	maxTime := nil.
	maxCase := nil.
	initialMilliseconds := Time primMillisecondClock.
	currentResult := Dictionary new.
	errors := IdentitySet new.
	
	[ condition value: iterations value: initialMilliseconds ] whileFalse: [ | generated result diff initialCaseTime case generationTime benchmarkingTime benchmarkStart gcTime benchmarkGcStart benchmarkGcTime gcEnd |
			initialCaseTime := Time primMillisecondClock.
			generated := nil.
			"Phase times in milliseconds; a phase that did not run takes 0."
			generationTime := 0.
			benchmarkingTime := 0.
			benchmarkStart := nil.
			"GC milliseconds of the benchmark alone; 0 when the benchmark did not run."
			benchmarkGcStart := nil.
			benchmarkGcTime := 0.

			isError := false.
			
			case := PBAProgram
		        from: [
				[
					self withHeapLimit: [
						gcTime := Smalltalk vm totalGCTime.
						generated := self genOne: conf.
						generationTime := (Time primMillisecondClock - initialCaseTime).
						benchmarkGcStart := Smalltalk vm totalGCTime.
						benchmarkStart := Time primMillisecondClock.
						self withTimeout: [ self bechmark: generated ] phase: 'benchmark' ] ] onErrorDo: [ :e |
						(e isKindOf: MateHeapLimitReached) ifTrue: [ generated := nil ].
						errors add: e description.
						invalids := invalids + 1.
						isError := true ].
						"When generation failed, the benchmark never started: the generation took until the failure."
						benchmarkStart
							ifNil: [ generationTime := Time primMillisecondClock - initialCaseTime ]
							ifNotNil: [ benchmarkingTime := Time primMillisecondClock - benchmarkStart ].
						gcEnd := Smalltalk vm totalGCTime.
						"gcTime covers generation and benchmark; benchmarkGcTime only the benchmark."
						gcTime := gcEnd - gcTime.
						benchmarkGcStart ifNotNil: [ benchmarkGcTime := gcEnd - benchmarkGcStart ].
					]
		        forClasses: {  }.

			case methodsToInstrument: self methodsToInstrument.

			result := (analyzer analyze: case) methodsCalled.
			
			diff := self diffBetween: currentResult and: result.

			"feed the generator"
			generated ifNotNil: [
				[ self withHeapLimit: [ self feed: conf input: generated diff: (diff values ifEmpty: [ 0 ] ifNotEmpty: [ diff values sum ]) ] ]
					on: MateHeapLimitReached
					do: [ :e |
						generated := nil.
						errors add: e description.
						isError := true ] ].
			
			
			"Saving the max time case"
			((maxTime isNil) or: [ benchmarkingTime > maxTime ]) ifTrue: [
				maxTime := benchmarkingTime.
				maxCase := generated.
			].
			
			"add the new case with the current code coverage result for this new generated"
			cases add: {
				('caseTotalCalls' -> (result values sum asFloat)).
				('gcTime' -> gcTime). 
				('benchmarkGcTime' -> benchmarkGcTime).
				('generationTime' -> generationTime).
				('benchmarkingTime' -> benchmarkingTime).
				('elapsedTime' -> (Time primMillisecondClock - initialCaseTime)).
				('elapsedMilliseconds' -> (Time primMillisecondClock - initialMilliseconds)).
				('newCalls' -> diff).
				('isError' -> isError)
			} asDictionary.
			
			"updating current total"
			result keysDo: [ :key | | value |
				value := result at: key.
				currentResult at: key ifPresent: [
					(currentResult at: key) max: value
				] ifAbsentPut: value
			].
			
			iterations := iterations + 1.
		].
	
	FLSerializer serialize: conf toFileNamed: (conf class name, '.fuel').

	^ {
		  ('errors' -> (errors inject: Dictionary new into: [ :dict :elem | | key |
				key := elem takeFirst: 200.
				dict at: key ifPresent: [ :curr | dict at: key put: (curr + 1) ]  ifAbsentPut: [ 1 ].
			dict])).
		  ('configuration' -> conf class name).
		  ('maxCaseTime' -> maxTime).
		  ('totalIterations' -> iterations).
		  ('totalTimeInMilliseconds' -> (Time primMillisecondClock - initialMilliseconds)).
		  ('reachedTotalCalls' -> (currentResult values sum asFloat)).
		  ('reachedCalls' -> currentResult).
		  ('validityRate' -> (iterations = 0 ifTrue: [ 0.0 ] ifFalse: [ (iterations - invalids / iterations) asFloat ])).
		  ('cases' -> cases) } asDictionary
]

{ #category : 'running' }
MatePaperBlocPerformanceExperiment >> feed: conf input: generated diff: diff [
	
	conf backPropagate: diff from: generated
]
