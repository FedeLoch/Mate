Class {
	#name : 'MateRegexGrammar',
	#superclass : 'MateOGGrammar',
	#category : 'Mate-Grammar Examples',
	#package : 'Mate',
	#tag : 'Grammar Examples'
}

{ #category : 'accessing' }
MateRegexGrammar >> defineObjectGraph [

	^ 'RxMatchOptimizer -> {
	ignoreCase: Boolean,
	prefixes: { type: [ Character ], collection: Set, sizeBetween: 0 and: 3 },
	nonPrefixes: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 },
	conditions: { type: [ ByteSymbol ], collection: Set, sizeBetween: 0 and: 2 },
	methodPredicates: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 },
	nonMethodPredicates: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 },
	predicates: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 },
	nonPredicates: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 },
	lookarounds: { type: [ Object ], collection: Set, sizeBetween: 0 and: 0 }
}

RxMatcher -> {
	matcher: RxmMarker,
	ignoreCase: Boolean,
	startOptimizer: RxMatchOptimizer,
	markerCount: { type: SmallInteger, between: 2 and: 10 }
}

RxmBranch -> {
	next: RxmBranch | RxmLink | RxmMarker | RxmPredicate | RxmSubstring,
	loopback: Boolean,
	"alternative: (RxmBranch | RxmLink | RxmMarker | RxmPredicate | RxmSubstring)?"
}

RxmLink -> {
	next: RxmBranch | RxmMarker | RxmPredicate | RxmSubstring
}

RxmMarker -> {
	next: RxmBranch | RxmLink | RxmMarker | RxmPredicate | RxmTerminator,
	index: { type: SmallInteger, between: 1 and: 1 }
}

RxmPredicate -> {
	next: RxmBranch | RxmLink | RxmMarker | RxmPredicate | RxmTerminator,
"	predicate: APredicate | BPredicate"
}

RxmSubstring -> {
	next: RxmBranch | RxmMarker | RxmPredicate | RxmTerminator,
	sample: { oneOf: { '''' . ''a'' . ''aa'' . ''ab'' . ''ac'' . ''b'' . ''ba'' . ''bb'' . ''bc'' . ''c'' . ''ca'' . ''cb'' . ''cc'' } }
}'
]
