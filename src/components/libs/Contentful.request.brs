' @import /components/libs/ContentfulResponse.brs

sub init()
  m._ERROR_CODE = 400
  m._HTTP_REQUEST_COMPLETED = 1
  m._INTERNAL_SERVER_ERROR_CODE = 500
  m._TOO_MANY_REQUESTS_CODE = 429
  m._SUCCESS_CODE = 200

  m._port = CreateObject("roMessagePort")
  m._urlTransfer = CreateObject("roUrlTransfer")

  m.top.functionName = "sendContentfulRequest"
end sub

sub sendContentfulRequest()
  options = _prepareOptions()
  retryCount = 0

  while (true)
    m._urlTransfer = CreateObject("roUrlTransfer")
    _sendRequest(options)
    message = Wait(m.top.timeout, m._port)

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

function _prepareOptions()
  options = {
    headers: { "Authorization": ["Bearer", m.top.accessToken].join(" ") },
    method: UCase(m.top.method),
    url: [m.top.baseUrl, m.top.path].join("/"),
  }

  options.headers.append(m.top.headers)

  if (m.top.body <> Invalid) then options.body = m.top.body
  if (m.top.queryParams <> Invalid) then options.url += _parseQueryParams(m.top.queryParams)

  return options
end function

sub _sendRequest(options as Object)
  m._urlTransfer.setUrl(options.url)
  m._urlTransfer.setRequest(options.method)

  for each headerKey in options.headers
    m._urlTransfer.addHeader(headerKey, options.headers[headerKey])
  end for

  m._urlTransfer.enableEncodings(true)
  m._urlTransfer.enablePeerVerification(false)
  m._urlTransfer.retainBodyOnError(true)
  m._urlTransfer.setMessagePort(m._port)

  if (options.method = "GET")
    m._urlTransfer.asyncGetToString()
  else if (options.method = "POST")
    body = ""
    if (options.body <> Invalid) then body = FormatJson(options.body)

    m._urlTransfer.asyncPostFromString(body)
  end if
end sub

function _parseResponse(responseString as String) as Dynamic
  try
    if (m.top.skipLinkResolution) then return ParseJson(responseString)

    return ContentfulResponse(responseString).parse({
      itemEntryPoints: m.top.itemEntryPoints,
      removeUnresolved: m.top.removeUnresolved,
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
  if (NOT m.top.retryOnError) then return false
  if (retryCount >= m.top.retryLimit) then return false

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
