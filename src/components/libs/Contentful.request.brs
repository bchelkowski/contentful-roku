' @import /components/libs/ContentfulResponse.brs

sub init()
  m._DEFAULT_METHOD = "GET"
  m._ERROR_CODE = 400
  m._HTTP_REQUEST_COMPLETED = 1
  m._INTERNAL_SERVER_ERROR_CODE = 500
  m._SUCCESS_CODE = 200
  m._TOO_MANY_REQUESTS_CODE = 429

  m._port = CreateObject("roMessagePort")
  m._requestOptions = {}
  m._urlTransfer = CreateObject("roUrlTransfer")

  m.top.observeFieldScoped("options", "_onOptionsChanged")
  m.top.functionName = "sendContentfulRequest"
end sub

sub sendContentfulRequest()
  options = m._requestOptions
  retryCount = 0

  while (true)
    m._urlTransfer = CreateObject("roUrlTransfer")
    _sendRequest()
    message = Wait(options.timeout, m._port)

    if (Type(message) = "roUrlEvent")
      if (message.getInt() = m._HTTP_REQUEST_COMPLETED)
        responseCode = message.getResponseCode()

        if (responseCode >= m._SUCCESS_CODE AND responseCode < m._ERROR_CODE)
          m.top.result = { id: m.top.id, data: _parseResponse(message.getString()), statusCode: responseCode }

          return
        else if (_shouldRetry(responseCode, retryCount))
          retryCount++
          _sleepBackoff(retryCount)
        else
          m.top.result = { id: m.top.id, error: message.getFailureReason(), statusCode: responseCode }

          return
        end if
      else
        m.top.result = { id: m.top.id }

        return
      end if
    else
      if (_shouldRetry(0, retryCount))
        m._urlTransfer.asyncCancel()
        retryCount++
        _sleepBackoff(retryCount)
      else
        m._urlTransfer.asyncCancel()
        m.top.result = { id: m.top.id }

        return
      end if
    end if
  end while
end sub

sub _onOptionsChanged(event as Object)
  userOptions = event.getData()

  if (userOptions = Invalid) then return

  accessToken = ""
  if (_getType(userOptions.accessToken) = "roString") then accessToken = userOptions.accessToken

  baseUrl = ""
  if (_getType(userOptions.baseUrl) = "roString") then baseUrl = userOptions.baseUrl

  method = m._DEFAULT_METHOD
  if (_getType(userOptions.method) = "roString") then method = UCase(userOptions.method)

  path = ""
  if (_getType(userOptions.path) = "roString") then path = userOptions.path

  options = {}
  options.append(userOptions)
  options.append({
    headers: { "Authorization": ["Bearer", accessToken].join(" ") },
    itemEntryPoints: [],
    method: method,
    retryLimit: 5,
    retryOnError: false,
    removeUnresolved: false,
    skipLinkResolution: false,
    timeout: 30000,
    url: [baseUrl, path].join("/"),
  })

  if (_getType(userOptions.queryParams) = "roAssociativeArray") then options.url += _parseQueryParams(userOptions.queryParams)

  m._requestOptions = options
end sub

sub _sendRequest()
  m._urlTransfer.setUrl(m._requestOptions.url)
  m._urlTransfer.setRequest(m._requestOptions.method)

  for each headerKey in m._requestOptions.headers
    m._urlTransfer.addHeader(headerKey, m._requestOptions.headers[headerKey])
  end for

  m._urlTransfer.enableEncodings(true)
  m._urlTransfer.enablePeerVerification(false)
  m._urlTransfer.retainBodyOnError(true)
  m._urlTransfer.setMessagePort(m._port)

  if (m._requestOptions.method = "GET")
    m._urlTransfer.asyncGetToString()
  else if (m._requestOptions.method = "POST")
    body = ""
    if (m._requestOptions.body <> Invalid) then body = FormatJson(m._requestOptions.body)

    m._urlTransfer.asyncPostFromString(body)
  end if
end sub

function _parseResponse(responseString as String) as Dynamic
  try
    if (m._requestOptions.skipLinkResolution) then return ParseJson(responseString)

    return ContentfulResponse(responseString).parse({
      itemEntryPoints: m._requestOptions.itemEntryPoints,
      removeUnresolved: m._requestOptions.removeUnresolved,
    })
  catch _error
    return responseString
  end try
end function

sub _sleepBackoff(retryCount as Integer)
  backoffMs = 1000

  for _i = 1 to retryCount - 1
    backoffMs *= 2
  end for

  Wait(backoffMs, m._port)
end sub

function _shouldRetry(statusCode as Integer, retryCount as Integer) as Boolean
  if (NOT m._requestOptions.retryOnError) then return false
  if (retryCount >= m._requestOptions.retryLimit) then return false

  return (statusCode = m._TOO_MANY_REQUESTS_CODE OR statusCode >= m._INTERNAL_SERVER_ERROR_CODE OR statusCode < 1)
end function

function _parseQueryParams(queryParams as Object) as String
  query = ""

  for each queryParamKey in queryParams
    if (query = "")
      query += "?"
    else
      query += "&"
    end if

    query += [queryParamKey.toStr(), queryParams[queryParamKey].toStr()].join("=")
  end for

  return query
end function

function _getType(value as Dynamic) as String
  return Type(Box(value), 3)
end function
