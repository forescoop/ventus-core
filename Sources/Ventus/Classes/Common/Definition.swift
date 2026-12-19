//
//  Definition.swift
//  Ventus
//
//  Created by javierfuchs on 10/1/17.
//
//

import Foundation

public struct Constants {
    public static let plist = "ForecastWindguruService"
    public static let frameworkBundle = "Ventus"
    public static let bundleResource = "Ventus"
}

public class Definition {

    public init() {}

    public var conversionDict: [String: Double?]? { Self.sharedConversion }

    public var beaufortArray: Array<[String: Any?]>? { Self.sharedBeaufort }

    public var definitionArray: Array<[String: Any?]>? {
        guard let info = info,
            let definition = info["definition"] as? Array<[String: Any?]> else {
                return nil
        }
        return definition
    }
    
    public func info(name: String) -> [String: Any?]? {
        guard let definitionArray = definitionArray else {
            return nil
        }
        for definitionInfo in definitionArray {
            if let definitionDictionary = definitionInfo[name] as? [String: Any?] {
                return definitionDictionary
            }
        }
        return nil
    }
    
    public func json(jsonFile: String) -> [String: Any]? {
        guard let path = fwkBundle?.path(forResource: jsonFile, ofType: "json"),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path))
        else {
            return nil
        }
        return try? JSONSerialization.jsonObject(with: data, options: .allowFragments) as? [String: Any]
    }

    private var info: [String: AnyObject]? { Self.sharedInfo }

    private static let sharedConversion = sharedInfo?["conversion"] as? [String: Double?]

    nonisolated(unsafe) private static let sharedBeaufort = sharedInfo?["bft"] as? Array<[String: Any?]>

    nonisolated(unsafe) private static let sharedInfo: [String: AnyObject]? = {
        guard let path = Bundle.module.path(forResource: Constants.plist, ofType: "plist") else { return nil }
        return NSDictionary(contentsOfFile: path) as? [String: AnyObject]
    }()
}

private extension Definition {

    var fwkBundle: Bundle? {
        Bundle.module
    }
}
