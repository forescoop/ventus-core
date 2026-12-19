package org.forescoop.ventus.data.provider

import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext

object SavedLimitedDataOnly : AbstractCoroutineContextElement(SavedLimitedDataOnlyKey)

object SavedLimitedDataOnlyKey : CoroutineContext.Key<SavedLimitedDataOnly>
