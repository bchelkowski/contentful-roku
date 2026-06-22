# Contentful Roku

BrightScript Contentful SDK

## Installation

```bash
npm i contentful-roku
```

## Quick Start

```brightscript
' @import /components/libs/ContentfulSDK.brs from contentful-roku

sub init()
  m._contentful = ContentfulSDK({
    accessToken: "<My_Contentful_Access_Token>",
    space: "<My_Contentful_Space_ID>",
    environment: "master", ' optional, defaults to "master"
    baseUrl: "https://cdn.contentful.com", ' optional, defaults to "https://cdn.contentful.com"
  })

  m._contentful.fetchSpace().then(onSpaceDataReceived)
end sub

sub onSpaceDataReceived(spaceData as Object)
  print spaceData
end sub
```

## Configuration

### Config Required Fields

- `accessToken` (String): Your Contentful Content Delivery API access token
- `space` (String): Your Contentful space ID

### Config Optional Fields

- `environment` (String): Environment ID (defaults to "master")
- `baseUrl` (String): Base URL for Contentful API (defaults to "https://cdn.contentful.com")
- `headers` (Object): Additional headers to include with requests
- `application` (String): Application identifier for User-Agent header
- `integration` (String): Integration identifier for User-Agent header

### Options

You can pass additional options associative array as the second parameter to include all locales in responses:

```brightscript
m._contentful = ContentfulSDK(config, {
  withAllLocales: true
})
```

### Options Fields

- `withAllLocales` (Boolean): Include all locales in responses (defaults to false)

## API Methods

### Space

#### fetchSpace()
Retrieve information about your space.

```brightscript
m._contentful.fetchSpace().then(sub(space as Object)
  print space.name
  print space.defaultLocale
end sub)
```

### Entry

#### fetchEntry(id, queryParams)
Fetch a single entry by ID.

```brightscript
m._contentful.fetchEntry("entryId").then(sub(response as Object)
  if response.items.count() > 0
    entry = response.items[0]
    print entry.fields
  end if
end sub)
```

#### fetchEntries(queryParams)
Fetch multiple entries with optional query parameters.

```brightscript
queryParams = {
  content_type: "blogPost",
  limit: 10,
  order: "-sys.createdAt"
}

m._contentful.fetchEntries(queryParams).then(sub(response as Object)
  for each entry in response.items
    print entry.fields.title
  end for
end sub)
```

### Asset

#### fetchAsset(id, queryParams)
Fetch a single asset by ID.

```brightscript
m._contentful.fetchAsset("assetId").then(sub(response as Object)
  if response.items.count() > 0
    asset = response.items[0]
    print asset.fields.file.url
  end if
end sub)
```

#### fetchAssets(queryParams)
Fetch multiple assets.

```brightscript
m._contentful.fetchAssets({ limit: 20 }).then(sub(response as Object)
  for each asset in response.items
    print asset.fields.title
  end for
end sub)
```

### Content Type

#### fetchContentType(id)
Fetch a single content type by ID.

```brightscript
m._contentful.fetchContentType("blogPost").then(sub(response as Object)
  print response.name
  print response.fields
end sub)
```

#### fetchContentTypes(queryParams)
Fetch all content types.

```brightscript
m._contentful.fetchContentTypes().then(sub(response as Object)
  for each contentType in response.items
    print contentType.name
  end for
end sub)
```

### Locale

#### fetchLocales(queryParams)
Fetch available locales for the space.

```brightscript
m._contentful.fetchLocales().then(sub(response as Object)
  for each locale in response.items
    print locale.name + " (" + locale.code + ")"
  end for
end sub)
```

### Tag

#### fetchTag(id)
Fetch a single tag by ID.

```brightscript
m._contentful.fetchTag("tagId").then(sub(response as Object)
  print response.name
end sub)
```

#### fetchTags(queryParams)
Fetch all tags.

```brightscript
m._contentful.fetchTags().then(sub(response as Object)
  for each tag in response.items
    print tag.name
  end for
end sub)
```

### Asset Key

#### createAssetKey(expiresAt)
Create an asset key for secure asset access.

```brightscript
expiresAt& = CreateObject("roDateTime").asSeconds() + 3600 ' 1 hour from now
m._contentful.createAssetKey(expiresAt&).then(sub(response as Object)
  print response.policy
  print response.secret
end sub)
```

## Query Parameters

You can use various query parameters to filter and customize your requests:

### Common Query Parameters

- `limit`: Number of items to return (max 1000)
- `skip`: Number of items to skip
- `order`: Field to order by (prefix with `-` for descending)
- `locale`: Specify locale (or use `*` for all locales)
- `select`: Specify which fields to return
- `include`: Include linked entries/assets (0-10 levels)

### Content-Specific Parameters

- `content_type`: Filter by content type ID
- `fields.<fieldName>`: Filter by field values
- `sys.id[in]`: Filter by multiple IDs

### Examples

```brightscript
' Fetch blog posts, ordered by creation date, with only title and body fields
queryParams = {
  content_type: "blogPost",
  order: "-sys.createdAt",
  select: "fields.title,fields.body,sys.id,sys.type",
  limit: 5
}

' Filter entries by field value
queryParams = {
  content_type: "product",
  "fields.category": "electronics",
  include: 2 ' Include 2 levels of linked content
}

' Get entries by multiple IDs
queryParams = {
  "sys.id[in]": ["id1", "id2", "id3"]
}
```

## Advanced Features

### Automatic Select Field Normalization

The SDK automatically adds required system fields (`sys.id` and `sys.type`) to your select queries if they're not already included:

```brightscript
' This query...
queryParams = { select: "fields.title" }

' Automatically becomes...
' queryParams = { select: "fields.title,sys.id,sys.type" }
```

### Array Parameter Handling

The SDK automatically converts array parameters to comma-separated strings:

```brightscript
queryParams = {
  "sys.id[in]": ["id1", "id2", "id3"]
}
' Becomes: "sys.id[in]": "id1,id2,id3"
```

### All Locales Support

When `withAllLocales` is enabled, the SDK automatically adds `locale: "*"` to applicable requests:

```brightscript
sdk = ContentfulSDK(config, { withAllLocales: true })
sdk.fetchEntries() ' Automatically includes locale: "*"
```

## User Agent

The SDK automatically sets a User-Agent header with the following format:

```
X-Contentful-User-Agent: [application]; [integration]; sdk contentful.roku; platform roku; os [roku_version]
```

You can customize the application and integration parts via the config:

```brightscript
ContentfulSDK({
  accessToken: "...",
  space: "...",
  application: "MyApp/1.0",
  integration: "MyIntegration/2.1"
})
```

## Error Handling

All methods return promises that can handle both success and error cases:

```brightscript
m._contentful.fetchEntries().then(sub(response as Object)
  ' Success
  print "Received " + response.total.toStr() + " entries"
end sub, sub(error as Object)
  ' Error
  print "Error fetching entries: " + error.toString()
end sub)
```

## Dependencies

This package requires [`@dazn/kopytko-utils`](https://www.npmjs.com/package/@dazn/kopytko-utils) for:
- `ArrayUtils` - Array manipulation utilities
- `getProperty` - Safe property access
- `getType` - Type checking utilities  
- `Promise` - Promise implementation
- `uuid` - UUID generation

## Response Structure

Responses from the Contentful API typically follow this structure:

```brightscript
{
  items: [/* array of entries/assets */],
  total: 42,
  skip: 0,
  limit: 100,
  includes: {
    Entry: [/* linked entries */],
    Asset: [/* linked assets */]
  }
}
```

## License

MIT License - see [LICENSE](LICENSE) file for details.
